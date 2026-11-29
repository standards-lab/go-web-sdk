#!/usr/bin/env bash
# draft-revision reports the draft-ietf-httpbis-resumable-upload revision package upload implements,
# its DraftRevision constant, when datatracker names a later revision or the RFC the draft became,
# and exits 1 when it reports. It reads the network and writes nothing; diagnostics go to stderr.
# Run it through `mise run currency`.
# See architecture/principles/rolling-currency.md
set -euo pipefail
cd "$MISE_PROJECT_ROOT"

source=upload/draft.go
draft=draft-ietf-httpbis-resumable-upload

pinned=$(sed -n 's/^const DraftRevision = \([0-9][0-9]*\)$/\1/p' "$source")
if [ -z "$pinned" ]; then
	echo "$source: no DraftRevision constant" >&2
	exit 2
fi
doc=$(curl -fsS "https://datatracker.ietf.org/doc/$draft/doc.json")
latest=$(jq -r .rev <<<"$doc")
rfc=$(jq -r '.rfc // empty' <<<"$doc")
if [ -n "$rfc" ]; then
	echo "$source: $draft $pinned -> RFC $rfc"
	exit 1
fi
if [ "$latest" != "$pinned" ]; then
	echo "$source: $draft $pinned -> $latest"
	exit 1
fi
