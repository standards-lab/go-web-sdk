# Middleware sourcing

This note records the unbuilt middleware: one hand-rolled item and three sourced ones. All three
sourced ones are planned under `v1.middleware` (`standards-lab/roadmap/v1.middleware.toml`), where
real client IP and compression each wait for a trigger.

The sourcing section of `architecture/standards/go-elemental/principles/dependencies.md` decides
whether a middleware is hand-rolled or sourced, and the README states where each kind lives.

## Path hygiene

Cleaning the path and stripping a trailing slash stay unbuilt. `net/http.ServeMux` already
redirects an unclean path and handles a trailing slash, and the condition for adding it, a real
client that needs behavior `ServeMux` does not give, has not arisen.

## Sourced middleware

| Concern | Why not hand-roll | Library |
|---|---|---|
| CORS | Preflight rules, `Vary` correctness, credentialed-origin restrictions, `Access-Control-Max-Age`, and Private Network Access headers. Wrong answers look right. | `github.com/rs/cors` |
| Real client IP | The parse is short, but `X-Forwarded-For` is attacker-controlled unless the trusted proxies are configured. | Implemented against a configured trusted-proxy list, with `chi/v5/middleware.RealIP` as the shape reference; Adam Pritchard's "The perils of the 'real' client IP" is the threat model. |
| Compression | `ResponseWriter` wrapping, content negotiation, skipping compressed media types, writer pooling, and preserving `Flusher`. | `github.com/klauspost/compress/gzhttp` |

Token verification and tracing are sourced too, in the infrastructure libraries rather than this
SDK: `github.com/coreos/go-oidc/v3` for OIDC against Keycloak, and `otelhttp` in
go-observability.

## What triggers each sourced middleware

Each waits on a consumer. The session that meets a trigger adds that middleware as a task under
`v1.middleware`.

- **Real client IP**: a reverse proxy or load balancer in front of the service, or a consumer
  that needs a trusted client identity, such as geo-blocking, abuse detection, or an audit trail
  keyed on IP. Until then `RemoteAddr` serves the request logger, the recoverer, and
  `middleware/rate-limit`. Once it is built, rate limiting takes its key from this middleware's
  output instead of `RemoteAddr`.
- **Compression**: a response large enough to pay for the wrapping, such as a paginated list over
  many rows or a bulk export, or an embedded client's JavaScript and CSS, served by `NewClient`.
- **CORS**: the client layer, `v1.client`.

## Maintenance of the hand-rolled set

Each release re-checks the hand-rolled set against `net/http` changes: `http.ResponseController`,
`ServeMux` pattern semantics, and new `http.Server` fields.
