// A small Google Play Developer API client: signs in as a service account
// (a JWT signed with node:crypto, exchanged for an access token) and sends
// JSON or file requests. No googleapis dependency.

import crypto from 'node:crypto';
import fs from 'node:fs';

const SCOPE = 'https://www.googleapis.com/auth/androidpublisher';
export const PLAY_API = 'https://androidpublisher.googleapis.com/androidpublisher/v3/applications';
export const PLAY_UPLOAD =
  'https://androidpublisher.googleapis.com/upload/androidpublisher/v3/applications';

const b64url = (data) => Buffer.from(data).toString('base64url');

async function accessToken(credsPath) {
  const key = JSON.parse(fs.readFileSync(credsPath, 'utf8'));
  const now = Math.floor(Date.now() / 1000);
  const claims = {
    iss: key.client_email,
    scope: SCOPE,
    aud: key.token_uri,
    iat: now,
    exp: now + 3600,
  };
  const unsigned = `${b64url(JSON.stringify({ alg: 'RS256', typ: 'JWT' }))}.${b64url(JSON.stringify(claims))}`;
  const signature = crypto
    .sign('RSA-SHA256', Buffer.from(unsigned), key.private_key)
    .toString('base64url');
  const res = await fetch(key.token_uri, {
    method: 'POST',
    headers: { 'content-type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams({
      grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer',
      assertion: `${unsigned}.${signature}`,
    }),
  });
  const json = await res.json();
  if (!res.ok)
    throw new Error(`Play sign-in failed: ${json.error_description ?? json.error ?? res.status}`);
  return json.access_token;
}

/** A request function for the Play API: request(url, {method, json, file}). */
export async function playClient(credsPath) {
  const token = await accessToken(credsPath);
  return async function request(url, { method = 'GET', json, file } = {}) {
    const res = await fetch(url, {
      method,
      headers: {
        authorization: `Bearer ${token}`,
        ...(json ? { 'content-type': 'application/json' } : {}),
        ...(file ? { 'content-type': 'image/png' } : {}),
      },
      body: json ? JSON.stringify(json) : file ? fs.readFileSync(file) : undefined,
    });
    const text = await res.text();
    const body = text ? JSON.parse(text) : null;
    if (!res.ok) {
      const err = new Error(
        `${method} ${url.replace(/\?.*/, '')}: ${res.status} ${body?.error?.message ?? text}`,
      );
      err.status = res.status;
      throw err;
    }
    return body;
  };
}
