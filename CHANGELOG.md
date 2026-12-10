# Changelog

All notable changes to `github.com/standards-lab/go-web-sdk` are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and the module adheres to
[Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [v0.22.0] - 2026-12-10

### Changed

- **Breaking:** `web.DecodeJSON` refuses a body whose strings, object names included, hold
  invalid UTF-8 or an unpaired surrogate escape such as `\ud800`, with a 400 `BodyError`, where it
  decoded them with U+FFFD in their place. Valid UTF-8 and paired surrogates decode as before. The
  other refusal reasons, the 413 on an overflow, and the refusal of trailing data are unchanged.
- `mise run currency` and `mise run upgrade` run the shared `scripts/currency.sh`, the script
  that sqlate, go-core, and go-storage run. It reports each module's go directive, its
  toolchain line, and its direct and Go tool requirements, not every indirect requirement.

## [v0.21.0] - 2026-12-02

### Changed

- `upload.Handler` takes a creation that carries no `Content-Type` and keeps
  `application/octet-stream` as the file's media type, which RFC 9110 §8.3 lets a recipient
  assume; draft-16 doesn't require the field. Browsers give some files no type, so a browser
  client sends such a creation without one, as `upload.Client.Create` does for an empty media
  type. A `Content-Type` that isn't a type/subtype media type is still answered 415.
- The `go-core` requirement is v0.15.0, which adds `event.EncodeJSON` and `event.DecodeJSON`, the
  CloudEvents JSON format, and makes no breaking change.
- Each package's unit tests sit in its `test/` directory as an external test package
  (`<pkg>/test/*_test.go`), `upload/uploadtest`'s and `webtest`'s included; the root package's
  are in `test/`. `upload`'s structured-field test vectors moved with them, to
  `upload/test/testdata/`. No exported API changes.
- The repository's check runs as step scripts in `scripts/check/` (`go.sh`, `lints.sh`), which
  `mise run check` runs in turn.
- Agent tasks live in `.agent/mise-tasks/`, loaded only by the `agent` profile (`mise.agent.toml`,
  under `MISE_ENV=agent`): one task per check step, and `test`, `vet`, and `lint`. The inline
  `build`, `test`, `vet`, and `lint` tasks are removed; a person's other tasks are unchanged.
- `mise run currency` and `mise run upgrade` run the shared `scripts/currency.sh`, the script
  go-core's and go-database's run. The upload draft-revision report moves to
  `scripts/draft-revision.sh`, which `mise run currency` runs after it.

## [v0.20.0] - 2026-11-28

### Added

- `web.EventStream`, the server-sent event writer, which `Config.EventStream` builds at wiring
  from a `web.EventStreamOptions`. `EventStream.Serve` writes the stream's headers and hands the
  handler a `web.EventSender`, whose `Send` and `Retry` write through go-core's `sse.Encoder` and
  flush each write. Before each write, the writer sets the connection's write deadline to
  `WriteTimeout` from now.
  The writer sends a keepalive comment whenever `EventStreamOptions.KeepAlive` (15 seconds by
  default) passes with nothing written, so a handler writes no keepalives of its own. A failed
  keepalive closes the sender.
  The stream ends when the request ends or when the run context `Server.Start` carries into the
  request ends, so a `Service` drains with a stream open.

### Changed

- `Server.Start` carries its context, the run context, into every request's context as a value,
  not as its parent, so an ordinary request still drains to completion when the run context ends.
- **Breaking:** the `go-core` requirement is v0.14.0, which pulls v0.13.0's raise break into every
  importer's build: `EventKind.Raise` takes a trailing `event.RaiseOptions`. The SDK doesn't call
  `EventKind.Raise`. go-core's changelog has the migration from v0.12.0.

## [v0.19.0] - 2026-11-27

A service accepts large files as resumable uploads: package `upload` serves and sends uploads as
draft-ietf-httpbis-resumable-upload-16 defines them, appending a chunk only once its SHA-256
digest matches and checking the whole file against its digest before handing it on. A store
shared across replicas is the consumer's, proven with the conformance suite in
`upload/uploadtest`.

### Added

- `upload.Handler`, the server side of the draft: `Handler.Routes` returns the `web.Group` a
  service mounts. The group creates an upload, sending a 104 (Upload Resumption Supported) ahead
  of its 201, and answers the HEAD, PATCH, and DELETE of each upload resource. The handler checks
  a completed upload against the creation's `Repr-Digest`, then passes it as an `upload.File`
  with its content to the consumer's `Complete` function.
- `upload.Client` and `upload.Resource`, the Go client: `Client.Create` creates the upload
  resource for a file, and `Resource.Send` appends it in chunks with their `Content-Digest`,
  resuming from the server's offset after an interruption.
- `upload.Store`, the interface an upload store satisfies in standard library types only, and
  `upload.MemoryStore`, a store within one process, made with `upload.NewMemoryStore`.
- `upload/uploadtest.Run`, the conformance suite a module runs against its own `Store`.
- `upload.FormatDigest` and `upload.ParseDigest`, which write and read a SHA-256 as an RFC 9530
  `Repr-Digest` or `Content-Digest` field value, and the RFC 9651 Structured Field subset the
  draft's fields use: `ParseInteger`, `FormatInteger`, `ParseBoolean`, `FormatBoolean`,
  `ParseDictionary`, `FormatDictionary`, `Dictionary`, and `Member`.
- `upload.DraftRevision` and `upload.InteropVersion`, the draft revision the package implements
  and the `Upload-Draft-Interop-Version` it sends and answers. `mise run currency` reports the
  pin as behind when the draft gains a revision or becomes an RFC.

### Changed

- CI runs jdx/mise-action v5.3.0.

## [v0.18.0] - 2026-11-19

A service serves its client application from the same binary: `web.NewClient` serves an embedded
Vite build, answering every client route with its HTML shell and serving its files with cache
validators. It is ported from the `sdk` package of spike-html-apps (2883d78); Added says how it
differs.

### Added

- `web.NewClient`, the handler that serves a client application from its Vite build, and
  `web.ClientOptions`, which configures it. It reads the manifest at `web.ManifestPath` and
  renders the shell once, at construction, writing the client's configuration as JSON into the
  element `web.ConfigElementID` names. It is mounted with `Router.SetNotFound` at the root or with
  `NewHandlerModule` under a prefix. It differs from the spike's handler in four ways. The
  entry's manifest key is a positional argument, so the zero-value `ClientOptions` selects every
  default. A malformed `Base` panics at wiring instead of returning an error. A manifest that
  names a static import it lacks, or an import with no file, fails construction with an error
  naming the import and the key that imports it. The shell and every build file outside the
  manifest's directories carry a strong content-hash ETag, and a matching `If-None-Match`
  answers 304.

### Changed

- CI runs jdx/mise-action v5.2.10.

## [v0.17.0] - 2026-11-11

Constructors and functions that take configuration take it as one value, not variadic option
functions or a long parameter list: `middleware.RequestID` takes a `middleware.RequestIDOptions`,
and a problem is written for a request with `web.Problem{...}.WriteFor`.

### Added

- `middleware.RequestIDOptions`, which configures `RequestID`. `Source` is asked first for
  the id and `TrustedHeader` names the inbound header echoed next; a nil `Source` or an
  empty `TrustedHeader` is unset, so the zero value generates every id.

### Changed

- **Breaking:** the `go-core` requirement is v0.12.0, which pulls its options break into every
  importer's build: `reactor.New` takes a trailing `reactor.Options` and `event.NewRecorder` an
  `event.Options` in place of variadic option functions, and `reactor.CancelWithin` returns a
  `time.Duration`. go-core's changelog has the migration from v0.11.0. The SDK calls neither.
- **Breaking:** `middleware.RequestID` takes a `RequestIDOptions` in place of variadic
  `RequestIDOption` values. A call with no option passes `middleware.RequestIDOptions{}`. The id's
  precedence is unchanged, and `RequestID` no longer panics on its options.
- `middleware.Recoverer` and `middleware.ContentType` write their problems with
  `Problem.WriteFor`; their responses are unchanged.

### Removed

- **Breaking:** `middleware.RequestIDOption` and the `WithIDSource` and `WithTrustedHeader` option
  functions. Set `RequestIDOptions.Source` and `RequestIDOptions.TrustedHeader`.
- **Breaking:** `web.WriteProblem`. Build a `web.Problem` and call its `WriteFor`, which sets
  `Instance` to the request path and applies the same defaults.

### Migrating from v0.16.0

- **A RequestID's options become one `middleware.RequestIDOptions` value.** Leave a field unset
  for its default.

  ```go
  // v0.16.0
  mw := middleware.RequestID()
  mw := middleware.RequestID(middleware.WithIDSource(traceID))
  mw := middleware.RequestID(middleware.WithTrustedHeader("X-Amzn-Trace-Id"))

  // v0.17.0
  mw := middleware.RequestID(middleware.RequestIDOptions{})
  mw := middleware.RequestID(middleware.RequestIDOptions{Source: traceID})
  mw := middleware.RequestID(middleware.RequestIDOptions{TrustedHeader: "X-Amzn-Trace-Id"})
  ```

- **`WriteProblem`'s arguments become a `web.Problem` value.** An empty title still defaults to
  the status text.

  ```go
  // v0.16.0
  err := web.WriteProblem(w, r, http.StatusConflict, "", "order already shipped")

  // v0.17.0
  err := web.Problem{Status: http.StatusConflict, Detail: "order already shipped"}.WriteFor(w, r)
  ```

## [v0.16.0] - 2026-11-11

### Added

- `Service` is the service runner: a composition root's `Graph`, its `LifecycleConfig`, `Logger`,
  and `Server` nodes, and the `Roots` it builds. `Service.Run(ctx, stderr)` builds `Roots` with
  `Server` and `LifecycleConfig`, runs the System under a `lifecycle.Coordinator` configured with
  `LifecycleConfig`'s value until `ctx` ends, and returns go-core's `process` exit code. On
  `Logger`'s value it logs "server ready" with the server's bound address once startup
  completes, "server stopped" on a clean drain, and "service failed" with the Coordinator's
  error, which names the failing node. A failed Build writes "service failed: <error>" to
  `stderr`, logs nothing, and starts nothing. `Run` panics before anything starts on a nil
  `Graph`, `LifecycleConfig`, `Logger`, or `Server`, an empty `Roots`, or a Build that did not
  reach `Logger`.

### Changed

- **Breaking:** the `go-core` requirement is v0.11.0, which pulls its graph and lifecycle break
  into every importer's build: `graph.Scope.After` is removed, and a node's order-only edges are
  declared at `Define` with `graph.After`; `graph.Graph.Observe` takes `func(graph.Ref)` in
  place of `func(string)`; `Define`, `Value`, `Fresh`, and `Group` panic on a name containing a
  comma or a newline; `graph.Dependency` gains a `Ref` field, so an unkeyed `Dependency` literal
  no longer compiles; and a `lifecycle.Monitored` value's runtime failure ends the run as
  `run: <node>: <error>`. go-core's changelog has the migration from v0.10.0. The SDK's existing
  API is unchanged.
- The package documentation's wiring example defines the readiness node with `g.Fresh` and ends
  in `web.Service{...}.Run`.

## [v0.15.2] - 2026-10-12

### Changed

- The `go-core` requirement is v0.8.0, whose Coordinator infers a readiness check only from a node
  value that implements both `lifecycle.Starter` and `lifecycle.ReadinessChecker`.
  `RegisterHealth`'s `/readyz` no longer lists node values that have `Ready` but no `Start`, in
  either its 200 or its 503 body. The SDK's API is unchanged.

## [v0.15.1] - 2026-10-09

### Changed

- The `go-core` requirement is v0.7.0, whose logger writes each record's time in `time.UTC`,
  whatever `time.Local` is. The SDK's own behavior is unchanged.

## [v0.15.0] - 2026-10-08

### Added

- `Doctor` is what `RegisterHealth` probes: a `lifecycle.ReadinessChecker` that also returns its
  `Checks`. Both `*lifecycle.Coordinator` and `*lifecycle.Readiness` satisfy it.

### Changed

- **Breaking:** the `go-core` requirement is v0.6.0, whose lifecycle runs a built `graph.System`.
  An importer still declaring a `lifecycle.Service` with `Add` must move to the graph: the
  `Server` is a graph node's value, a `lifecycle.Subsystem` and a `lifecycle.Monitored`, which the
  Coordinator starts, shuts down, and watches through `Err` without a `Monitor` call.
- `RegisterHealth` takes a `Doctor` in place of a `*lifecycle.Coordinator`, so the value of a
  `lifecycle.Readiness` node works: the node that mounts the probes can be built before the
  Coordinator exists. A caller passing a Coordinator compiles unchanged. It reads the `Doctor` on
  every request, so an unbound `Readiness` reports `"lifecycle"` alone, not ready, until
  `lifecycle.New` binds it. A nil `Doctor` panics at wiring.
- The checks `/readyz` reports after `"lifecycle"` follow the System's layer order, and
  definition order within a layer, as `Coordinator.Checks` returns them, in place of the stage
  start order. The probe bodies, statuses, and headers are unchanged.

## [v0.14.0] - 2026-09-30

### Added

- `Transfer` sets the connection deadlines of a route that moves a large body. Each deadline is
  the grace plus the time the body's size, capped at the route's limit, takes at the minimum
  rate. `WidenUpload(w, r)` sets the read deadline from the declared `Content-Length` and the
  write deadline a grace later; `WidenDownload(w, size)` sets the write deadline. A writer with no
  connection deadlines, such as a test recorder, has none to set, and both return nil.
  `Config.Transfer(limit)` builds a `Transfer` from the configuration and leaves a disabled
  timeout disabled; `NewTransfer` builds one from explicit values. `Limit` returns the limit to
  pass to `ReadUpload`.
- `Config.TransferRate` (`transfer_rate`, overridden by `<BLOCK>_TRANSFER_RATE`) is the slowest pace
  a client is allowed, in bytes per second. It defaults to 64 KiB/s.

### Changed

- **Breaking:** the read and write timeouts default to 30 seconds each, down from 1 minute and 15
  minutes. They are sized for a request that moves no large body; a route that moves one widens
  its own deadlines through `Transfer`, and must not sit under a `middleware.Timeout` shorter
  than its transfer.

## [v0.13.0] - 2026-09-30

A review of the whole repository closes `goals.v1.storage.tasks.suite`: the loggers move into the
constructors, `PathUUID` is promoted from go-web-service, unused exports are removed, and the
godoc states each contract once, on its symbol.

### Added

- `PathUUID` reads a `{name}` path value as a UUID in canonical form, promoted from
  go-web-service's `sdk.PathID`. `PathError` reports a value that does not parse and maps itself
  to a 400, like the package's other request errors.
- `Recorder.Flush` lets a handler that asserts `http.Flusher` flush through `Recorder`; the flush
  commits an implicit 200.
- `Liveness` and `Readiness` send `Cache-Control: no-store`.

### Changed

- The `go-core` requirement is v0.5.0; the port override uses its `config.SetFromEnv`.
- **Breaking:** `NewErrorWriter` takes the `*slog.Logger` its records go to as its first
  argument, and `NewServer` takes one as its third, bridging `http.Server.ErrorLog` at warn
  level. A nil logger panics in both.
- **Breaking:** `Paging.Total` is `*int`, nil for a read that did not count, matching
  `Page.Total`. The zero `Paging` is now an uncounted read, so a read that forgets its total
  emits none instead of a counted 0.
- **Breaking:** `ErrorWriter` sends a handler's returned `Problem` (or `*Problem`) as is, after
  its own errors and before the matchers. A zero status is sent as 500, and an empty `instance`
  as the request path. Before, the matchers saw the `Problem`, and an unclaimed one was a 500.
  Only a `Problem` that is itself the returned error is sent this way; one wrapped inside another
  error still reaches the matchers like any error. A matcher that claimed a returned `Problem` is
  therefore bypassed only when the `Problem` is returned bare.
- `Handle`'s and `ErrorWriter`'s log records carry `client.address`, as the middleware's do.
- `DecodeJSON` rejects anything after the JSON value with the single reason "unexpected data
  after the JSON value"; before, a second object reported an unknown field. A read that fails
  after the value is reported as the read's own error.
- `RegisterHealth` builds its readiness handler once; the checks are still read on every request.
- The godoc states each contract once, on its symbol. Each package comment keeps the
  cross-cutting facts (the wiring rule, the server's lifecycle, the routing order, the problem
  model, the read grammar) and lists every exported name in a short inventory per section.

### Fixed

- `WriteObject` cleared only its own validators when the object failed to open, so the problem
  answering it kept a `Content-Disposition`, `Cache-Control`, or `Content-Encoding` the handler
  had set for the object: a browser saved the JSON 404 or 503 under the file's name. It now
  clears every representation header (`Content-Range` and `Expires` included) before returning
  the error, and sets `Cache-Control: no-store`, so the problem is not cached in the object's
  place.
- `ParseQuery` accepted a filter with an empty name (`?=x`), and a `page` large enough to
  overflow the data layer's offset. Both are now a `*QueryError`.
- `IfMatch` accepted a `+`-signed version and read only the first of several `If-Match` lines.
  Both are now a `*PreconditionError`.
- `ReadUpload` accepted a `Content-Type` with no subtype (`image`). It is now a 415.
- `Server.Shutdown` left connections open when its context ended before the drain did. It now
  closes the connections net/http still tracks and returns the context's error; hijacked
  connections and handlers still running are left to the caller.
- `middleware.RequestID` echoed a trusted header's value whatever its length or bytes. It now
  echoes 1 to 128 visible ASCII characters and generates an id otherwise.
- `middleware.BodyLimit`'s documentation claimed the 413's detail named `DecodeJSON`'s limit; it
  names the limit the body hit.

### Removed

- **Breaking:** `ErrorWriter.Log` and `Server.Log`, replaced by the constructors' logger.
- **Breaking:** `NoTotal`, replaced by a nil `Paging.Total`.
- **Breaking:** `ErrorWriter.Status` (use `ErrorWriter.Problem(err).Status`), `NewEnv`
  (`Config.Env` carries the names `Finalize` composed), `Module.Prefix`, `Group.HandleFunc`, and
  `webtest.Probe`. No workspace repository called them.

## [v0.12.0] - 2026-09-29

The download header builder and the logging of a 5xx's cause, promoted from go-web-service's
storage layer, where they were staged: `goals.v1.storage.tasks.suite`.

### Added

- `Attachment` returns the `Content-Disposition` value of a download (RFC 6266): the quoted
  filename, with a quote or a backslash escaped. For a name outside printable ASCII or holding a
  `%`, which some browsers percent-decode in a plain filename, the quoted filename is a fallback
  with an underscore for each such character, followed by the name as `filename*` in RFC 8187's
  encoding, with any invalid UTF-8 carried as U+FFFD. No control character reaches the header.
  `WriteObject` keeps the header when a handler sets it first.

### Changed

- `ErrorWriter.Write` logs the cause of every 5xx it sends through the writer's logger
  (`ErrorWriter.Log`, slog's default when unset), with the attributes `Handle`'s failure records
  carry and the response's status: a 503 at warn level, every other 5xx at error level, and a
  cause that is the request's own cancellation, the client having gone away, at debug level. The
  response still withholds the cause from the wire. A 4xx is not logged.

## [v0.11.0] - 2026-09-24

The read contract's cursor, the raw-body helpers, and the object proxy, for a service that stores
files through the SDK: `goals.v1.storage.tasks.service`.

### Added

- `Query.Cursor` and `Limits.Cursor`: `cursor` is a reserved parameter naming a read by the token
  a previous page returned, accepted only where `Limits.Cursor` opts the read in and otherwise a
  `*QueryError`. A cursor read has `Page` 0, and a cursor together with `page` is a
  `*QueryError`.
- `Page.More` and `Page.Next`: whether a further page exists, and the token that continues to it.
- `Paging`, what a fulfilled read reports beyond its items (total, more, next), onto which a data
  layer's collection type maps directly, and `NoTotal`, the total of a read that did not count.
  The zero `Paging` reports a counted, empty read.
- `ReadUpload` and `Upload`: accept a raw body by its headers before any byte is read — a
  parsable `Content-Type` and a declared `Content-Length` within the caller's limit — and bound
  the body at that limit. `Upload.MediaType` is the type lower-cased without parameters, for a
  consumer's allowlist. `UploadError` maps itself: 415 for a missing, unparsable, or
  consumer-refused type, 411 for a chunked body with no declared length, 413 for a declared
  length over the limit. A request with neither a length nor chunked encoding has no body and is
  a 0-byte upload.
- `WriteObject` and `Object`: proxy a stored object as the response to a GET or HEAD with
  `Content-Type` (`application/octet-stream` when empty), `Content-Length` (omitted for a
  negative size), `ETag`, `Last-Modified`, and `X-Content-Type-Options: nosniff`. Preconditions
  are answered from the `Object` alone (RFC 9110 §13.2.2): a weakly matching `If-None-Match`, or
  an `If-Modified-Since` no earlier than the change when `If-None-Match` is absent, answers 304.
  The bytes come from an opener called only when they are sent, so a revalidation or a `HEAD`
  never touches the store, and an opener's error is returned uncommitted for the error writer.
- `webtest.Raw`: a request body sent as is under its own media type, by value or pointer.

### Changed

- **Breaking:** `NewPage` takes a `Paging` in place of the total.
- **Breaking:** `Page.Total` is `*int`, omitted from the envelope when the read did not count, so
  an uncounted read never reads as an empty collection; a page read by cursor omits `page`, and
  the envelope always carries `more`.
- **Breaking:** `cursor` is reserved. It no longer passes through as a filter, and a read whose
  `Limits` do not opt in refuses it with a 400.
- 411 and 415 join the error writer's default detail set, as request-shaped statuses. A consumer
  matcher mapping its own error to either status without a `Detail` of its own now sends the
  error text as the problem's detail.
- The go-core pin moves to v0.4.1.

## [v0.10.0] - 2026-09-18

### Added

- `middleware.NotProbe`, `Maybe`'s predicate for excluding `web.HealthPath` and `web.ReadyPath`
  from a middleware that would otherwise judge them — a rate limit among them, since an
  orchestrator's probe answered by that middleware instead of the handler it protects reads as
  the process being down.

## [v0.9.0] - 2026-09-17

### Added

- `Problem.Error`, so a `Problem` serves directly as the `error` a caller receives, with no
  wrapper type needed to bridge it to the interface. It's a value-receiver method, matching
  `Problem`'s own `Write`/`WriteFor`/`MarshalJSON` rather than the pointer-receiver convention of
  this package's other error types (`QueryError`, `PreconditionError`, `BodyError`): every
  existing call site constructs and passes `Problem` by value, and a value-receiver `Error`
  keeps a bare `Problem{}` usable as an `error` with no address-of needed.

## [v0.8.0] - 2026-09-14

The adapter's remaining items and the hand-rolled middleware set, closing
`goals.v1.web.tasks.adapter` and `goals.v1.web.tasks.middleware`.

### Added

- `Recorder` and `WrapWriter`, exported from `Handle`'s private wrapped-writer type: the first
  `WriteHeader` or `Write` commits the response and its status, `Status` and `Committed` read
  it back, and wrapping is idempotent so several middleware share one instance per request.
- `middleware.Recoverer` — the request chain's recovery point. It recovers a handler panic,
  logs the value and a stack trace, and writes a 500 problem document if nothing was committed
  yet, sharing `Recorder` with `RequestLogger` in either chain order. A panic after a response
  was already committed re-raises as `http.ErrAbortHandler` instead, ending the connection
  rather than completing a truncated body as a clean response. `http.ErrAbortHandler` itself
  passes through untouched.
- `Recorder.FlushError`, so a `Flush` through `http.ResponseController` commits an implicit 200
  the same way a `Write` does, instead of reaching past `Recorder` to the underlying writer.
- `ProblemMatcher`, **breaking**, replacing `StatusMatcher`: a matcher returns a `Problem`, not
  just a status, so a consumer can give its own errors a type URI, title, and extension members
  instead of every problem the SDK writes coming back `about:blank`. `ErrorWriter.Problem`
  centralizes the mapping; `Status` and `Write` are both one step removed from it now, and a
  matcher's own `Detail` always ships rather than being gated by the writer's detail set.
- `Problem.Extras`, `Problem.MarshalJSON`/`UnmarshalJSON`, and `Problem.WriteFor` (`Instance`
  defaulted from the request path).
- `Readiness` and `RegisterHealth`, **breaking**, take a `notReady Problem`, so a consumer can
  give readiness failures their own type, title, and detail instead of the `checks` member
  riding a bare `about:blank` problem. `Status` and the `checks` extension member stay the
  probe's own regardless of what the consumer sets.
- `Router.SetNotFound`/`SetMethodNotAllowed` and `Group.SetNotFound`/`SetMethodNotAllowed`, to
  override the router's and a module's answer to a request that matches no route.
- `Config.MaxHeaderBytes` and `Server.Log`: a header-block-size limit with no SDK default (unset,
  `net/http`'s own `DefaultMaxHeaderBytes` applies), and a wiring-time bridge from
  `http.Server.ErrorLog` to a `*slog.Logger`.
- `Config.FinalizeBlock`, finalizing under a caller-named block instead of `"server"`, so a
  second `Config` — a management listener — composes distinct environment names under the same
  prefix.
- `WithRequestID`/`RequestIDFrom`, carrying a request's correlation id on its context;
  `Problem.WriteFor` surfaces it as the `request_id` extension member.
- `middleware.RequestID`, `WithIDSource`, `WithTrustedHeader` — mints a correlation id per
  request (generated by default; a source function or an explicitly trusted inbound header may
  supply one instead), sets it on the request's context and the `X-Request-Id` response header.
  `WithIDSource` is the seam an infrastructure library fills with a trace id.
- `middleware.Timeout`, `middleware.Headers`, `middleware.Maybe`, `middleware.ContentType`, and
  `middleware.BodyLimit` — the rest of the hand-rolled middleware catalog: a context deadline
  with no response of its own, a fixed response-header set, conditional application of another
  middleware, a `Content-Type` allowlist gate, and a request-body size limit that composes with
  `DecodeJSON` into a 413 with no glue code.
- `middleware.RequestLogger` gains `http.route` (the matched pattern) and `request_id`
  attributes, present when the request matched a route and carries a correlation id
  respectively.

### Removed

- `StatusMatcher` and `WriteProblemWith`, **breaking** — replaced by `ProblemMatcher` and
  `Problem`'s own `Extras`/`WriteFor`.

### Changed

- A request matching no route, or matching one under the wrong method, now answers with an RFC
  9457 problem document (the `Allow` header preserved on a 405) instead of `net/http.ServeMux`'s
  plain-text answer, on both `Router` and a compiled `Module`.
- `NewEnv`, **breaking**: takes a `block string` parameter alongside the prefix. Nothing outside
  this package calls it directly; `Config.Finalize`'s own signature is unchanged.
- `middleware.RequestLogger`, `middleware.Recoverer`, and `Handle`'s failure logs name the
  request by OpenTelemetry's semantic conventions (`http.request.method`, `url.path`,
  `http.response.status_code`, `client.address`) instead of the SDK's own (`method`, `path`,
  `status`, `remote_addr`); `duration` is unchanged. Not a compile break, but an operational one
  for a log pipeline keyed to the old names.
- `middleware.RequestLogger` no longer recovers panics itself. `middleware.Recoverer` is now
  the chain's one recovery point, and the panic value moved to its log record; `RequestLogger`
  logs only the resulting status.

Four breaking changes in this release: the matcher reshape, `Readiness`/`RegisterHealth`'s new
parameter, `WriteProblemWith`'s removal, and `NewEnv`'s new parameter. No workspace repository
links against this SDK's working tree (each pins a released version), so none is an immediate
build break — `go-web-service` and `go-web-sdk-template` each get their own migration step once
this releases, gated on `goals.v1.web.tasks.migration`.

### Fixed

- `middleware.RequestLogger` recorded the wrong status for a handler that wrote a body and only
  then called `WriteHeader`: its own wrapped writer missed the implicit commit on `Write`,
  unlike `Handle`'s. It now wraps through the shared `Recorder`.
- A handler panic dropped the client's connection with no response anywhere in the SDK's error
  story; `middleware.Recoverer` answers it with a 500 problem document instead.
- `Recorder.WriteHeader` committed on a 1xx status other than 101, so a handler using informational
  responses (`103 Early Hints`) before its real one could lose its problem response on a later
  panic. It now defers committing until the final status, matching `net/http`'s own treatment.
- `middleware.RequestLogger(nil)` and `middleware.Recoverer(nil)` now panic at construction with
  a clear message instead of panicking obscurely (and, for `Recoverer`, losing the original
  panic value) on the first request.
- `Handle` and `middleware.Recoverer` discarded the error a problem document's encoder returned,
  typically a dropped client connection; both now log it.

## [v0.7.0] - 2026-09-07

The integration toolkit beside `web`, promoted from the reference service's harness with its
API as built: a library whose infrastructure is exercised by integration testing ships its
toolkit beside it. The module depends on `github.com/standards-lab/go-core v0.4.0`, whose
`process/processtest` package is the toolkit's process half.

### Added

- `webtest` — the HTTP half of the toolkit. `Client` issues requests against a running service
  over one connection and returns each `Response` whole; `Response.Expect`, `Response.JSON`,
  and `Decode` read it, and `Response.Problem` asserts an RFC 9457 document as `web` writes
  one. `IfMatch` is the precondition header a guarded command takes, quoted as `web.IfMatch`
  requires. `Live` reports whether a service answers its liveness probe, the condition a harness
  passes to `processtest`'s `Await`. `Probe`, the unit-tier recorder helper, moves here from
  the internal test package.

### Changed

- The module's own tests import the public `webtest`; `internal/webtest` is retired.

## [v0.6.0] - 2026-09-05

The request side of a handler, promoted from the reference service and the SQL DSL
experiment: the If-Match precondition parse, the strict body decode, and the error-returning
handler adapter that removes the rejection plumbing every handler repeated. The query parser
takes the operator grammar the experiment left open. The SDK still maps only its own
vocabulary: each of its error types carries its status, sealed from extension, and the
consumer's matchers decide everything else.

### Added

- `web`: `IfMatch` reads a request's version precondition from the If-Match header, exactly one
  strong entity-tag holding an integer version; a missing or malformed header is a
  `*PreconditionError`, which `ErrorWriter` maps to a 428 or a 400 built in. Promoted from the
  reference service's sdk package.
- `web`: `DecodeJSON` reads a request body strictly as one JSON value of the given type: bounded
  at the caller's limit, unknown fields rejected, nothing after the first value. A rejected body
  is a `*BodyError`, which `ErrorWriter` maps to a 413 when the body is over its limit and a
  400 otherwise. Promoted from the reference service's per-domain `decode`, which answered 400
  for an oversized body.
- `web`: the query parser's filter grammar gains operators: `field[op]=value` names one, the
  bare `field=value` names none, and a repeated parameter carries several values under one
  filter. The operator passes through as text for the data layer to validate; an operator on
  `page`, `size`, or `sort`, or a malformed key, is a `*QueryError`.
- `web`: `HandlerFunc`, `Handle`, `Group.SetErrorWriter`, and `Group.HandleErr` — the
  error-returning handler adapted through an `ErrorWriter`, so a handler's body reads as its
  success path and every rejection is one return statement. The stdlib handler signature stays
  the primary contract. The adapter never writes a second response: an error returned after a
  response was committed is logged, through `ErrorWriter.Log`'s logger or slog's default, and
  nothing more is written.
- `web`: `ErrorWriter.Detail` adds statuses whose problems carry the error text as their
  detail member, for a surface whose clients need the reason. The built-in set is 400, 413,
  and 428.

### Changed

- `web`: `Query.Filters` is an ordered `[]Filter` — field, operator, values — in place of
  `url.Values`, sorted by field then operator so a composed predicate is deterministic.
- `web`: `ErrorWriter.Write` decides the detail member from the writer's detail set rather
  than from the single status 400.

## [v0.5.0] - 2026-08-28

The read parse consolidated and the error-to-problem mapping, promoted from the reference
service's sdk package with both slices of evidence in hand. The SDK maps its own vocabulary
and nothing else's: HTTP status policy for infrastructure errors is declared by the consumer
through matchers, keeping the application SDK and the infrastructure libraries peers on
go-core.

### Added

- `web`: `ParseQuery` parses a read request's query string in full into the new `Query` —
  page, size, and sort under the caller's `Limits`, and every remaining parameter as the
  filter set — so a handler cannot parse the paging parameters and forget to strip them from
  the filters. A rejected parameter is a `*QueryError`.
- `web`: `ErrorWriter` turns a handler's returned error into an RFC 9457 problem response
  through a composed `StatusMatcher` list: `*QueryError` → 400 built in, the consumer's
  matchers decide the rest in order, first match wins, 500 the fallback. The detail member
  carries the error text only on a 400; no internal error's text reaches the wire.

### Changed

- `web`: `NewPage` takes the read's `Query` in place of the removed `Directives`.

### Removed

- `web`: `ParseDirectives`, `Directives`, and `DirectiveError`, absorbed by `ParseQuery`,
  `Query`, and `QueryError` — one way to parse a read, one flat result.

## [v0.4.0] - 2026-08-26

The HTTP side of paginated reads: the request directives parsed from the query string, and the
success envelope. The contract carries no storage detail — directive field names are lexical
here, and whether one names a readable field is the data layer's check.

### Added

- `web`: `ParseDirectives` reads `page`, `size`, and `sort` (`sort=name,-code`, honored across
  repeated parameters) into the new `Directives` and `Sort` types, under a caller-supplied
  `Limits` — the SDK holds no policy numbers of its own, and invalid limits panic as a wiring
  mistake. A malformed or out-of-bounds parameter returns a `*DirectiveError` for the handler
  to map to its own 400 problem, consistent with the SDK minting no problem types. `Page[T]` is
  the `items`/`page`/`size`/`total` success envelope, assembled by `NewPage` — nil items
  marshal as `[]`, never `null` — and written with `WriteJSON`.

## [v0.3.1] - 2026-08-24

### Changed

- The go-core pin moves to v0.3.0, which adds the `process` package and builds on Go 1.27.
  Nothing in the SDK uses the new package; the pin is the committed steady state for consumers
  building on this release.

## [v0.3.0] - 2026-08-21

`RegisterHealth` takes the coordinator directly and queries it live on every request, instead of a
fixed slice of checks captured once at registration: a service the coordinator gains afterward now
appears on the next probe instead of vanishing from it.

### Changed

- `web`: `RegisterHealth(m Mounter, lc *lifecycle.Coordinator)` replaces `RegisterHealth(m Mounter,
  checks ...lifecycle.Check)`. It prepends the coordinator itself, under the fixed name
  `"lifecycle"`, to `lc.Checks()`, evaluated fresh on every request. `Readiness` is unchanged, and
  still takes a caller-supplied check list directly.

## [v0.2.0] - 2026-08-21

The named readiness check moves to its process-level home: `Readiness` and `RegisterHealth` now
consume go-core's `lifecycle.Check`, and `web.Check` is removed.

### Changed

- `web`: `Readiness` and `RegisterHealth` consume `lifecycle.Check` values. The aggregation, the
  nil-checker rule, and the 503 problem document are unchanged. The lifecycle-wiring example in
  the package documentation declares the server as a `lifecycle.Service` in `StageRoot` —
  started after every numbered stage, drained first — replacing the hook wiring.
- The module requires `github.com/standards-lab/go-core v0.2.0` and Go 1.27.

### Removed

- `web.Check`, replaced by `lifecycle.Check`, moved verbatim. The field names are unchanged, so
  a call site updates by qualifying the type.

## [v0.1.0] - 2026-08-19

The first release of the web SDK: the `web` and `middleware` packages. The module depends on the
standard library and `github.com/standards-lab/go-core v0.1.0`.

### Added

- `web` — the HTTP layer. `NewServer` wraps an `http.Server` built from a finalized `Config` and a
  caller-composed handler; `Start` binds on the calling goroutine and only then serves in the
  background, so a bind failure is a returned error, and `Start`, `Shutdown`, and `Err` match
  go-core's lifecycle hook and monitor contracts, so a composition root wires the server as bare
  method values. The tri-state `Config` (nil is unset and takes the default; an explicit zero
  survives the load) implements the Merge and Finalize contract of go-core's `config` package.
  `Group`, `Module`, and `Router` compose the route tree: `NewModule` compiles a group tree once,
  with middleware ordered root to leaf then route, and seals it, so late mutation panics;
  the router dispatches by longest-prefix match on segment boundaries and falls back to a native
  `ServeMux`, which satisfies `Mounter`, so `RegisterHealth` mounts `/healthz` and `/readyz`
  outside every module's middleware. Error responses are RFC 9457 problem documents (`Problem`,
  `WriteProblem`, `WriteProblemWith`; every emitted problem is `about:blank`, with type URIs left
  to the consumer), `WriteJSON` writes success bodies, and `Middleware` with `Chain` composes
  handler wrappers in argument order.
- `middleware` — the middleware implementations. `RequestLogger` emits one record per request
  through a caller-supplied `*slog.Logger`, demotes a successful probe to debug, logs a panicking
  handler at error before the panic continues, and wraps the `ResponseWriter` so the recorded
  status, `http.ResponseController`, and `io.ReaderFrom` all keep working.

[Unreleased]: https://github.com/standards-lab/go-web-sdk/compare/v0.22.0...HEAD
[v0.22.0]: https://github.com/standards-lab/go-web-sdk/compare/v0.21.0...v0.22.0
[v0.21.0]: https://github.com/standards-lab/go-web-sdk/compare/v0.20.0...v0.21.0
[v0.20.0]: https://github.com/standards-lab/go-web-sdk/compare/v0.19.0...v0.20.0
[v0.19.0]: https://github.com/standards-lab/go-web-sdk/compare/v0.18.0...v0.19.0
[v0.18.0]: https://github.com/standards-lab/go-web-sdk/compare/v0.17.0...v0.18.0
[v0.17.0]: https://github.com/standards-lab/go-web-sdk/compare/v0.16.0...v0.17.0
[v0.16.0]: https://github.com/standards-lab/go-web-sdk/compare/v0.15.2...v0.16.0
[v0.15.2]: https://github.com/standards-lab/go-web-sdk/compare/v0.15.1...v0.15.2
[v0.15.1]: https://github.com/standards-lab/go-web-sdk/compare/v0.15.0...v0.15.1
[v0.15.0]: https://github.com/standards-lab/go-web-sdk/compare/v0.14.0...v0.15.0
[v0.14.0]: https://github.com/standards-lab/go-web-sdk/compare/v0.13.0...v0.14.0
[v0.13.0]: https://github.com/standards-lab/go-web-sdk/compare/v0.12.0...v0.13.0
[v0.12.0]: https://github.com/standards-lab/go-web-sdk/compare/v0.11.0...v0.12.0
[v0.11.0]: https://github.com/standards-lab/go-web-sdk/compare/v0.10.0...v0.11.0
[v0.10.0]: https://github.com/standards-lab/go-web-sdk/compare/v0.9.0...v0.10.0
[v0.9.0]: https://github.com/standards-lab/go-web-sdk/compare/v0.8.0...v0.9.0
[v0.8.0]: https://github.com/standards-lab/go-web-sdk/compare/v0.7.0...v0.8.0
[v0.7.0]: https://github.com/standards-lab/go-web-sdk/compare/v0.6.0...v0.7.0
[v0.6.0]: https://github.com/standards-lab/go-web-sdk/compare/v0.5.0...v0.6.0
[v0.5.0]: https://github.com/standards-lab/go-web-sdk/compare/v0.4.0...v0.5.0
[v0.4.0]: https://github.com/standards-lab/go-web-sdk/compare/v0.3.1...v0.4.0
[v0.3.1]: https://github.com/standards-lab/go-web-sdk/compare/v0.3.0...v0.3.1
[v0.3.0]: https://github.com/standards-lab/go-web-sdk/compare/v0.2.0...v0.3.0
[v0.2.0]: https://github.com/standards-lab/go-web-sdk/compare/v0.1.0...v0.2.0
[v0.1.0]: https://github.com/standards-lab/go-web-sdk/releases/tag/v0.1.0
