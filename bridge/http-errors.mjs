// Errors the HTTP server turns into a status code and a JSON message.

export function httpError(status, message) {
  return Object.assign(new Error(message), { status });
}

/** A number from a request body, or a 400. */
export function num(v, name) {
  const n = Number(v);
  if (!Number.isFinite(n)) throw httpError(400, `invalid ${name}`);
  return n;
}
