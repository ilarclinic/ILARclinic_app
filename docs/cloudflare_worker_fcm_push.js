/**
 * Cloudflare Worker Proxy for FCM HTTP v1 Push Notifications (Spark Plan $0)
 * Delivers system-tray push notifications to Android & iOS even when the app is KILLED.
 *
 * Required Cloudflare Worker Secret (Dashboard -> Settings -> Variables & Secrets):
 *   FIREBASE_SERVICE_ACCOUNT_JSON = <Full JSON string of Firebase Service Account key>
 *
 * Route:
 *   POST /push/send
 *   Body: { tokens: string[], title: string, body: string, data?: Record<string, string> }
 */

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

function base64UrlEncode(input) {
  const bytes = typeof input === 'string'
    ? new TextEncoder().encode(input)
    : new Uint8Array(input);
  let binary = '';
  for (let i = 0; i < bytes.byteLength; i++) {
    binary += String.fromCharCode(bytes[i]);
  }
  return btoa(binary).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}

function pemToArrayBuffer(pem) {
  const clean = pem
    .replace(/-----BEGIN PRIVATE KEY-----/g, '')
    .replace(/-----END PRIVATE KEY-----/g, '')
    .replace(/\s+/g, '');
  const binary = atob(clean);
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i++) {
    bytes[i] = binary.charCodeAt(i);
  }
  return bytes.buffer;
}

let cachedAccessToken = null;
let cachedTokenExpMs = 0;

async function getGoogleAccessToken(serviceAccount) {
  const now = Date.now();
  if (cachedAccessToken && now < cachedTokenExpMs - 60000) {
    return cachedAccessToken;
  }

  const iat = Math.floor(now / 1000);
  const exp = iat + 3600;
  const header = base64UrlEncode(JSON.stringify({ alg: 'RS256', typ: 'JWT' }));
  const claimSet = base64UrlEncode(
    JSON.stringify({
      iss: serviceAccount.client_email,
      scope: 'https://www.googleapis.com/auth/firebase.messaging',
      aud: 'https://oauth2.googleapis.com/token',
      iat,
      exp,
    }),
  );

  const signingInput = `${header}.${claimSet}`;
  const key = await crypto.subtle.importKey(
    'pkcs8',
    pemToArrayBuffer(serviceAccount.private_key),
    { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' },
    false,
    ['sign'],
  );

  const signature = await crypto.subtle.sign(
    'RSASSA-PKCS1-v1_5',
    key,
    new TextEncoder().encode(signingInput),
  );

  const jwt = `${signingInput}.${base64UrlEncode(signature)}`;
  const tokenRes = await fetch('https://oauth2.googleapis.com/token', {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams({
      grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer',
      assertion: jwt,
    }),
  });

  const tokenData = await tokenRes.json();
  if (!tokenRes.ok || !tokenData.access_token) {
    throw new Error(`OAuth token exchange failed: ${JSON.stringify(tokenData)}`);
  }

  cachedAccessToken = tokenData.access_token;
  cachedTokenExpMs = now + (tokenData.expires_in || 3600) * 1000;
  return cachedAccessToken;
}

export default {
  async fetch(request, env) {
    if (request.method === 'OPTIONS') {
      return new Response(null, { status: 204, headers: corsHeaders() });
    }

    const url = new URL(request.url);
    if (request.method !== 'POST' || url.pathname !== '/push/send') {
      return jsonResponse({ success: false, error: 'Method or route not allowed' }, 405);
    }

    if (!env.FIREBASE_SERVICE_ACCOUNT_JSON) {
      return jsonResponse(
        { success: false, error: 'FIREBASE_SERVICE_ACCOUNT_JSON secret not configured' },
        500,
      );
    }

    try {
      const sa = JSON.parse(env.FIREBASE_SERVICE_ACCOUNT_JSON);
      const body = await request.json();
      const tokens = Array.isArray(body.tokens)
        ? body.tokens.map((t) => String(t).trim()).filter(Boolean)
        : [];
      const title = String(body.title || 'ILAR Clinic').trim();
      const messageBody = String(body.body || '').trim();
      const rawData = body.data && typeof body.data === 'object' ? body.data : {};

      if (tokens.length === 0) {
        return jsonResponse({ success: true, sent: 0, failed: 0, unregisteredTokens: [] });
      }

      const stringData = {};
      for (const [k, v] of Object.entries(rawData)) {
        if (v !== null && v !== undefined) {
          stringData[String(k)] = String(v);
        }
      }

      const accessToken = await getGoogleAccessToken(sa);
      const fcmEndpoint = `https://fcm.googleapis.com/v1/projects/${sa.project_id}/messages:send`;

      let sent = 0;
      let failed = 0;
      const unregisteredTokens = [];

      await Promise.all(
        tokens.map(async (token) => {
          const payload = {
            message: {
              token,
              notification: { title, body: messageBody },
              data: stringData,
              android: {
                priority: 'HIGH',
                notification: {
                  channel_id: 'ilar_clinic_high_priority',
                  sound: 'default',
                  default_vibrate_timings: true,
                },
              },
              apns: {
                headers: { 'apns-priority': '10' },
                payload: {
                  aps: {
                    sound: 'default',
                    badge: 1,
                  },
                },
              },
            },
          };

          const res = await fetch(fcmEndpoint, {
            method: 'POST',
            headers: {
              Authorization: `Bearer ${accessToken}`,
              'Content-Type': 'application/json',
            },
            body: JSON.stringify(payload),
          });

          if (res.ok) {
            sent += 1;
          } else {
            failed += 1;
            const errJson = await res.json().catch(() => ({}));
            const errStr = JSON.stringify(errJson);
            if (errStr.includes('UNREGISTERED') || errStr.includes('NOT_FOUND')) {
              unregisteredTokens.push(token);
            }
          }
        }),
      );

      return jsonResponse({
        success: true,
        sent,
        failed,
        unregisteredTokens,
      });
    } catch (err) {
      return jsonResponse(
        { success: false, error: err?.message || 'Push worker error' },
        500,
      );
    }
  },
};
