/**
 * Cloudflare Worker Proxy for Renflair OTP SMS (`sms.renflair.in/V1.php`)
 * Keeps Firebase on the free Spark plan ($0) and hides both the Renflair API key
 * and generated OTPs completely off the Flutter client binary using stateless HMAC-SHA256 tokens.
 *
 * Required Cloudflare Worker Secrets (Settings -> Variables and Secrets):
 *   RENFLAIR_API_KEY      = Your Renflair API key
 *   OTP_SIGNING_SECRET    = Any random 32+ character secret string
 *
 * Optional Variable:
 *   RENFLAIR_COUNTRY_PREFIX = "" (leave unset for 10-digit PHONE, or "91" if your Renflair plan expects 91XXXXXXXXXX)
 */

const RENFLAIR_URL = 'https://sms.renflair.in/V1.php';
const OTP_TTL_MS = 5 * 60 * 1000; // 5 minutes

function corsHeaders() {
  return {
    'Access-Control-Allow-Origin': '*',
    'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
    'Access-Control-Allow-Headers': 'Content-Type',
    'Content-Type': 'application/json',
  };
}

function jsonResponse(payload, status = 200) {
  return new Response(JSON.stringify(payload), {
    status,
    headers: corsHeaders(),
  });
}

function generateSixDigitOtp() {
  const arr = new Uint32Array(1);
  crypto.getRandomValues(arr);
  return String(100000 + (arr[0] % 900000));
}

async function hmacHex(secret, message) {
  const enc = new TextEncoder();
  const key = await crypto.subtle.importKey(
    'raw',
    enc.encode(secret),
    { name: 'HMAC', hash: 'SHA-256' },
    false,
    ['sign'],
  );
  const sig = await crypto.subtle.sign('HMAC', key, enc.encode(message));
  return Array.from(new Uint8Array(sig))
    .map((b) => b.toString(16).padStart(2, '0'))
    .join('');
}

function timingSafeEqualHex(a, b) {
  if (typeof a !== 'string' || typeof b !== 'string' || a.length !== b.length) {
    return false;
  }
  let diff = 0;
  for (let i = 0; i < a.length; i++) {
    diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  }
  return diff === 0;
}

function parseRenflairResult(status, rawText) {
  let parsed = null;
  try {
    parsed = JSON.parse(rawText);
  } catch (_) {}

  if (status < 200 || status >= 300) {
    return {
      ok: false,
      errorMessage:
        (parsed && (parsed.message || parsed.error || parsed.msg)) ||
        `Renflair HTTP ${status}`,
    };
  }

  if (parsed && typeof parsed === 'object') {
    const statusStr = String(parsed.status ?? '').toUpperCase();
    if (
      parsed.return === false ||
      parsed.status === false ||
      statusStr === 'FAILED' ||
      statusStr === 'ERROR' ||
      statusStr === 'FALSE'
    ) {
      return {
        ok: false,
        errorMessage:
          parsed.message || parsed.error || parsed.msg || 'Renflair rejected SMS send',
      };
    }
    return { ok: true };
  }

  const upper = String(rawText || '').toUpperCase();
  if (upper.includes('ERROR') || upper.includes('INVALID') || upper.includes('FAIL')) {
    return { ok: false, errorMessage: rawText.trim() || 'Renflair rejected SMS send' };
  }
  return { ok: true };
}

export default {
  async fetch(request, env) {
    if (request.method === 'OPTIONS') {
      return new Response(null, { status: 204, headers: corsHeaders() });
    }

    const url = new URL(request.url);
    const isConfigured = Boolean(env.RENFLAIR_API_KEY && env.OTP_SIGNING_SECRET);

    if (request.method === 'GET' && (url.pathname === '/' || url.pathname === '/health')) {
      return jsonResponse({
        success: true,
        provider: 'renflair',
        service: 'ILAR Clinic OTP Gateway',
        configured: isConfigured,
        endpoints: ['POST /otp/send', 'POST /otp/verify'],
      });
    }

    if (!isConfigured) {
      return jsonResponse(
        {
          success: false,
          errorMessage: 'Worker missing RENFLAIR_API_KEY or OTP_SIGNING_SECRET secrets.',
        },
        500,
      );
    }

    if (request.method !== 'POST') {
      return jsonResponse({ success: false, errorMessage: 'Method not allowed' }, 405);
    }

    const body = await request.json().catch(() => ({}));

    if (url.pathname === '/otp/send') {
      const mobile10 = String(body.mobileNumber || '').replace(/\D/g, '').slice(-10);
      if (mobile10.length !== 10) {
        return jsonResponse(
          { success: false, responseCode: 400, errorMessage: 'Invalid 10-digit mobile number.' },
          400,
        );
      }

      const prefix = String(env.RENFLAIR_COUNTRY_PREFIX || '').replace(/\D/g, '');
      const targetPhone = prefix ? `${prefix}${mobile10}` : mobile10;
      const otp = generateSixDigitOtp();

      const sendUrl = new URL(RENFLAIR_URL);
      sendUrl.searchParams.set('API', env.RENFLAIR_API_KEY);
      sendUrl.searchParams.set('PHONE', targetPhone);
      sendUrl.searchParams.set('OTP', otp);

      const res = await fetch(sendUrl.toString(), { method: 'GET' });
      const rawText = await res.text();
      const check = parseRenflairResult(res.status, rawText);

      if (!check.ok) {
        return jsonResponse(
          {
            success: false,
            responseCode: 400,
            errorMessage: check.errorMessage,
          },
          400,
        );
      }

      const expiresAtMs = Date.now() + OTP_TTL_MS;
      const sig = await hmacHex(
        env.OTP_SIGNING_SECRET,
        `${mobile10}:${otp}:${expiresAtMs}`,
      );

      return jsonResponse({
        success: true,
        responseCode: 200,
        verificationId: `${expiresAtMs}.${sig}`,
        timeout: 60,
        errorMessage: null,
      });
    }

    if (url.pathname === '/otp/verify') {
      const mobile10 = String(body.mobileNumber || '').replace(/\D/g, '').slice(-10);
      const verificationId = String(body.verificationId || '').trim();
      const code = String(body.code || '').trim();

      if (mobile10.length !== 10 || !verificationId || code.length < 4) {
        return jsonResponse(
          {
            success: false,
            responseCode: 400,
            errorMessage: 'Missing mobileNumber, verificationId, or OTP code.',
          },
          400,
        );
      }

      const parts = verificationId.split('.');
      if (parts.length !== 2) {
        return jsonResponse(
          {
            success: false,
            responseCode: 505,
            verificationStatus: 'VERIFICATION_FAILED',
            errorMessage: 'Invalid verification session. Please tap Resend OTP.',
          },
          400,
        );
      }

      const expiresAtMs = Number(parts[0]);
      const providedSig = parts[1];
      if (!Number.isFinite(expiresAtMs) || Date.now() > expiresAtMs) {
        return jsonResponse(
          {
            success: false,
            responseCode: 705,
            verificationStatus: 'VERIFICATION_EXPIRED',
            errorMessage: 'OTP expired. Please tap Resend OTP.',
          },
          400,
        );
      }

      const expectedSig = await hmacHex(
        env.OTP_SIGNING_SECRET,
        `${mobile10}:${code}:${expiresAtMs}`,
      );
      const matched = timingSafeEqualHex(expectedSig, providedSig);

      if (!matched) {
        return jsonResponse(
          {
            success: false,
            responseCode: 702,
            verificationStatus: 'VERIFICATION_FAILED',
            errorMessage: 'Incorrect OTP. Please try again.',
          },
          400,
        );
      }

      return jsonResponse({
        success: true,
        responseCode: 200,
        verificationStatus: 'VERIFICATION_COMPLETED',
        errorMessage: null,
      });
    }

    return jsonResponse({ success: false, errorMessage: 'Not found' }, 404);
  },
};
