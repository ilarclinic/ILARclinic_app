/**
 * Cloudflare Worker Proxy for ILAR Clinic Brevo Email Notifications
 * Keeps Firebase on the free Spark plan ($0) while keeping BREVO_API_KEY
 * completely off the Flutter client binary.
 *
 * Required Cloudflare Worker Secret (Dashboard -> Settings -> Variables & Secrets):
 *   BREVO_API_KEY = xkeysib-...
 *
 * Route:
 *   POST /email/send
 *   Body: { subject, htmlContent, recipientName?, toEmail? }
 */

const BREVO_URL = 'https://api.brevo.com/v3/smtp/email';
const DEFAULT_CLINIC_EMAIL = 'ilarclinic@gmail.com';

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

export default {
  async fetch(request, env) {
    if (request.method === 'OPTIONS') {
      return new Response(null, { status: 204, headers: corsHeaders() });
    }

    const url = new URL(request.url);
    if (request.method !== 'POST' || url.pathname !== '/email/send') {
      return jsonResponse({ success: false, error: 'Method or route not allowed' }, 405);
    }

    if (!env.BREVO_API_KEY) {
      return jsonResponse(
        { success: false, error: 'BREVO_API_KEY secret is not configured' },
        500,
      );
    }

    try {
      const body = await request.json();
      const subject = String(body.subject || '').trim();
      const htmlContent = String(body.htmlContent || '').trim();
      const recipientName = String(body.recipientName || 'ILAR Clinic Desk').trim();
      const toEmail = String(body.toEmail || DEFAULT_CLINIC_EMAIL).trim();

      if (!subject || !htmlContent) {
        return jsonResponse(
          { success: false, error: 'subject and htmlContent are required' },
          400,
        );
      }

      const brevoRes = await fetch(BREVO_URL, {
        method: 'POST',
        headers: {
          'api-key': env.BREVO_API_KEY,
          'content-type': 'application/json; charset=utf-8',
          accept: 'application/json',
        },
        body: JSON.stringify({
          sender: { name: 'ILAR Clinic', email: DEFAULT_CLINIC_EMAIL },
          to: [{ email: toEmail, name: recipientName }],
          subject,
          htmlContent,
        }),
      });

      const data = await brevoRes.json().catch(() => ({}));
      if (!brevoRes.ok) {
        return jsonResponse(
          { success: false, status: brevoRes.status, error: data },
          brevoRes.status,
        );
      }

      return jsonResponse({ success: true, messageId: data.messageId || null });
    } catch (err) {
      return jsonResponse(
        { success: false, error: err?.message || 'Unexpected worker error' },
        500,
      );
    }
  },
};
