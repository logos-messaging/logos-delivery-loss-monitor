## Sends awaiting an outcome event, matched by message hash. `send` returns the hash
## before the node emits any event for it.

{.push raises: [].}

import std/tables
import results

const OutcomeGraceMs* = 60_000'i64

type
  PendingEventKind* {.pure.} = enum
    Propagated
    Sent
    Failed

  SendEvent* = object
    kind*: PendingEventKind
    error*: string
    atMs*: int64

  PendingSend* = object
    probeId*: string
    topic*: string
    sendAtMs*: int64

  Outcome* = object ## What the publisher turns into a `publish` record.
    probeId*: string
    topic*: string
    sendAtMs*: int64
    atMs*: int64
    hash*: string
    outcome*: string
    error*: string

  PendingSends* = object
    pending: Table[string, PendingSend]
    capacity: int
    maxAgeMs: int64

func init*(T: type PendingSends, capacity: int, deliveryWindowSec: int64): T =
  PendingSends(
    pending: initTable[string, PendingSend](),
    capacity: capacity,
    maxAgeMs: deliveryWindowSec * 1000 + OutcomeGraceMs,
  )

func len*(p: PendingSends): int =
  p.pending.len

func isFull*(p: PendingSends): bool =
  p.pending.len >= p.capacity

func register*(p: var PendingSends, hash: string, entry: PendingSend) =
  ## Tracks a send the node accepted.
  p.pending[hash] = entry

func onEvent*(p: var PendingSends, hash: string, ev: SendEvent): Opt[Outcome] =
  ## Returns an outcome when the event settles a registered send. The first event of
  ## a send settles it; later ones, and events for an unknown hash, are ignored.
  var entry: PendingSend
  if not p.pending.pop(hash, entry):
    return Opt.none(Outcome)
  let name =
    case ev.kind
    of PendingEventKind.Propagated: "propagated"
    of PendingEventKind.Sent: "sent"
    of PendingEventKind.Failed: "error"
  Opt.some(
    Outcome(
      probeId: entry.probeId,
      topic: entry.topic,
      sendAtMs: entry.sendAtMs,
      atMs: max(ev.atMs, entry.sendAtMs),
      hash: hash,
      outcome: name,
      error: ev.error,
    )
  )

func sweep*(p: var PendingSends, nowMs: int64): seq[Outcome] =
  ## Settles sends that got no event within the node's delivery window as `timeout`.
  var expired: seq[string]
  for hash, entry in p.pending:
    if nowMs - entry.sendAtMs > p.maxAgeMs:
      expired.add(hash)
  for hash in expired:
    var entry: PendingSend
    if p.pending.pop(hash, entry):
      result.add(
        Outcome(
          probeId: entry.probeId,
          topic: entry.topic,
          sendAtMs: entry.sendAtMs,
          atMs: nowMs,
          hash: hash,
          outcome: "timeout",
        )
      )
