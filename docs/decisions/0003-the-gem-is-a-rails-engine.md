# The gem is a Rails engine

Status: accepted
Date: 2026-12-26

## Context

The name promised a Rails engine, but the gem had only the flow logic: each application had to write its own controller,
pages and table.

## Decision

Ship them in this gem, with `rails` as a dependency. The core keeps not knowing about Rails, and `Web` loads only when
Rails is present. The wizard has a single address, and the row is locked while an answer is processed.

## Consequences

- An application needs a migration, a route and a flow.
- `on_complete` runs in the transaction that finishes the flow, so what it writes in the same database happens once or
  not at all. Emails and calls to other services belong in a job.
- Whoever wants the logic without Rails installs Rails anyway.
