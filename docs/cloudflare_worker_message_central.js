/**
 * Cloudflare Worker Proxy for Message Central VerifyNow OTP SMS
 * Keeps Firebase on the free Spark plan ($0) while hiding Message Central
 * credentials completely off the Flutter client binary.
 *
 * Required Cloudflare Worker Secrets (Dashboard -> Settings -> Variables & Secrets):
 *   MC_CUSTOMER_ID = C-5B7494A65425449
 *   MC_KEY         = <your Base64 password>
 *   MC_EMAIL       = ilarclinic@gmail.com
 */

const MC_BASE = 'https://cpaas.messagecentral.com';

let cachedToken = null;
let cachedTokenExpMs = 0;

function corsHeaders() {
  return {
    'Access-Control-Allow-Origin': '*',
    'Access-Control-Allow-Methods': 'POST, OPTIONS',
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

function decodeJwtExpMs(jwt) {
  try {
    const parts = jwt.split('.');
    if (parts.length < 2) return 0;
    const base64 = parts[1].replace(/-/g, '+').replace(/_/g, '/');
    const padded = base64 + '='.repeat((4 - (base64.length % 4)) % 4);
    const json = JSON.parse(atob(padded));
    return typeof json.exp === 'number' ? json.exp * 1000 : 0;
  } catch {
    return 0;
  }
}

async function getAuthToken(env, forceRefresh = false) {
  const now = Date.now();
  if (
    !forceRefresh &&
    cachedToken &&
    (!cachedTokenExpMs || now < cachedTokenExpMs - 120000)
  ) {
    return cachedToken;
  }

  const params = new URLSearchParams({
    customerId: env.MC_CUSTOMER_ID,
    key: env.MC_KEY,
    scope: 'NEW',
    country: '91',
  });
  if (env.MC_EMAIL) {
    params.set('email', env.MC_EMAIL);
  }

  const res = await fetch(
    `${MC_BASE}/auth/v1/authentication/token?${params.toString()}`,
    { headers: { accept: '*/*' } },
  );
  const data = await res.json().catch(() => ({}));
  if (!res.ok || !data.token) {
    throw new Error(`Token generation failed (${res.status})`);
  }

  cachedToken = data.token;
  cachedTokenExpMs = decodeJwtExpMs(data.token);
  return cachedToken;
}

async function fetchWithToken(env, url, init = {}) {
  let token = await getAuthToken(env);
  let res = await fetch(url, {
    ...init,
    headers: { ...(init.headers || {}), authToken: token },
  });
  if (res.status === 401) {
    token = await getAuthToken(env, true);
    res = await fetch(url, {
      ...init,
      headers: { ...(init.headers || {}), authToken: token },
    });
  }
  return res;
}

export default {
  async fetch(request, env) {
    if (request.method === 'OPTIONS') {
      return new Response(null, { status: 204, headers: corsHeaders() });
    }

    const url = new URL(request.url);
    if (!env.MC_CUSTOMER_ID || !env.MC_KEY) {
      return jsonResponse(
        {
          success: false,
          errorMessage: 'Worker missing MC_CUSTOMER_ID or MC_KEY secrets.',
        },
        500,
      );
    }

    if (request.method !== 'POST') {
      return jsonResponse({ success: false, errorMessage: 'Method not allowed' }, 405);
    }

    const body = await request.json().catch(() => ({}));

    if (url.pathname === '/otp/send') {
      const mobileNumber = String(body.mobileNumber || '').replace(/\D/g, '').slice(-10);
      const countryCode = String(body.countryCode || '91').replace(/\D/g, '') || '91';
      const otpLength = Math.min(8, Math.max(4, Number(body.otpLength || 6)));

      if (mobileNumber.length !== 10) {
        return jsonResponse(
          { success: false, responseCode: 400, errorMessage: 'Invalid 10-digit mobile number.' },
          400,
        );
      }

      const sendParams = new URLSearchParams({
        countryCode,
        flowType: 'SMS',
        otpLength: String(otpLength),
        mobileNumber,
      });

      const res = await fetchWithToken(
        env,
        `${MC_BASE}/verification/v3/send?${sendParams.toString()}`,
        { method: 'POST' },
      );
      const raw = await res.json().catch(() => ({}));
      const data = raw.data || {};
      const ok = res.status === 200 && Number(raw.responseCode) === 200 && !!data.verificationId;

      return jsonResponse(
        {
          success: ok,
          responseCode: Number(raw.responseCode) || res.status,
          verificationId: data.verificationId || null,
          timeout: Number(data.timeout) || 60,
          errorMessage: ok ? null : data.errorMessage || raw.message || 'Failed to send OTP',
        },
        ok ? 200 : 400,
      );
    }

    if (url.pathname === '/otp/verify') {
      const verificationId = String(body.verificationId || '').trim();
      const code = String(body.code || '').trim();

      if (!verificationId || code.length < 4) {
        return jsonResponse(
          { success: false, responseCode: 400, errorMessage: 'Missing verificationId or OTP code.' },
          400,
        );
      }

      const verifyParams = new URLSearchParams({ verificationId, code });
      const res = await fetchWithToken(
        env,
        `${MC_BASE}/verification/v3/validateOtp?${verifyParams.toString()}`,
        { method: 'GET' },
      );
      const raw = await res.json().catch(() => ({}));
      const data = raw.data || {};
      const status = data.verificationStatus || null;
      const effectiveCode = Number(data.responseCode || raw.responseCode || res.status);
      const ok =
        res.status === 200 &&
        Number(raw.responseCode) === 200 &&
        status === 'VERIFICATION_COMPLETED';

      return jsonResponse(
        {
          success: ok,
          responseCode: effectiveCode,
          verificationStatus: status,
          errorMessage: ok ? null : data.errorMessage || raw.message || 'Invalid OTP',
        },
        ok ? 200 : 400,
      );
    }

    return jsonResponse({ success: false, errorMessage: 'Not found' }, 404);
  },
};
