## Publishes probes at a fixed rate per topic and turns send events into `publish` records.

{.push raises: [].}

import chronicles, chronos, results
import logos_delivery
import ./[clock, keys, pending, probe, records, scheduler, session, shutdown, state]

logScope:
  topics = "lossmon publisher"

const
  SweepInterval = 10.seconds
  IdlePoll = 500.milliseconds

type
  OwnProbeHook* = proc(probeId: string, nowMs: int64) {.gcsafe, raises: [].}

  Publisher* = ref object
    client: MessagingClient
    state: ClientState
    session: Session
    topics: seq[string]
    ratePerTopic: float
    payloadBytes: int
    pending: PendingSends
    onOwnProbe: OwnProbeHook

proc newPublisher*(
    client: MessagingClient,
    state: ClientState,
    session: Session,
    topics: seq[string],
    ratePerTopic: float,
    payloadBytes: int,
    pendingCapacity: int,
    deliveryWindowSec: int64,
    onOwnProbe: OwnProbeHook,
): Publisher =
  Publisher(
    client: client,
    state: state,
    session: session,
    topics: topics,
    ratePerTopic: ratePerTopic,
    payloadBytes: payloadBytes,
    pending: PendingSends.init(pendingCapacity, deliveryWindowSec),
    onOwnProbe: onOwnProbe,
  )

proc emit(p: Publisher, o: Outcome) =
  p.state.enqueue(
    Record(
      kind: RecordKind.Publish,
      atMs: o.atMs,
      sendAtMs: o.sendAtMs,
      probeId: o.probeId,
      hash: o.hash,
      topic: o.topic,
      outcome: o.outcome,
      error: o.error,
    )
  )

proc onSendEvent(p: Publisher, hash: string, kind: PendingEventKind, error = "") =
  let settled =
    p.pending.onEvent(hash, SendEvent(kind: kind, error: error, atMs: nowMs()))
  if settled.isSome():
    p.emit(settled.get())

proc listen*(p: Publisher): Result[void, string] =
  ## Subscribes to the node's send events.
  let ctx = p.client.brokerCtx
  discard MessagePropagatedEvent.listen(
    ctx,
    proc(e: MessagePropagatedEvent) {.async: (raises: []).} =
      p.onSendEvent(e.messageHash, PendingEventKind.Propagated),
  ).valueOr:
    return err("cannot listen for MessagePropagatedEvent: " & error)
  discard MessageSentEvent.listen(
    ctx,
    proc(e: MessageSentEvent) {.async: (raises: []).} =
      p.onSendEvent(e.messageHash, PendingEventKind.Sent),
  ).valueOr:
    return err("cannot listen for MessageSentEvent: " & error)
  discard MessageErrorEvent.listen(
    ctx,
    proc(e: MessageErrorEvent) {.async: (raises: []).} =
      p.onSendEvent(e.messageHash, PendingEventKind.Failed, e.error),
  ).valueOr:
    return err("cannot listen for MessageErrorEvent: " & error)
  ok()

proc publishOne(p: Publisher, topic: string) {.async: (raises: [CancelledError]).} =
  if p.pending.isFull():
    inc p.state.counters.missedTicks
    return
  let probeId = newProbeId().valueOr:
    error "cannot make a probe id", reason = error
    inc p.state.counters.missedTicks
    return
  let payload = encodeProbe(p.session.keys.current(), probeId, p.payloadBytes).valueOr:
    error "cannot build a probe", reason = error
    inc p.state.counters.missedTicks
    return
  let sendAtMs = nowMs()
  let hash = (
    await p.client.send(
      MessageEnvelope.init(topic, payload, ephemeral = p.session.cfg.ephemeral)
    )
  ).valueOr:
    warn "send refused", reason = $error
    inc p.state.counters.missedTicks
    return
  let idHex = probeId.toHex0x()
  p.onOwnProbe(idHex, sendAtMs)
  p.pending.register(
    hash.to0xHex(), PendingSend(probeId: idHex, topic: topic, sendAtMs: sendAtMs)
  )

proc runTopic(
    p: Publisher, topic: string, phase: Duration
) {.async: (raises: [CancelledError]).} =
  var schedule = RateSchedule.init(Moment.now() + phase, p.ratePerTopic)
  while not isRequested():
    let now = Moment.now()
    if now < schedule.nextAt():
      await sleepAsync(min(schedule.nextAt() - now, IdlePoll))
      continue
    let tick = schedule.advance(now)
    p.state.counters.missedTicks += int64(tick.missed)
    if tick.fire:
      await p.publishOne(topic)

proc runSweeper(p: Publisher) {.async: (raises: [CancelledError]).} =
  while not isRequested():
    await sleepAsync(SweepInterval)
    for o in p.pending.sweep(nowMs()):
      p.emit(o)

proc hasPending*(p: Publisher): bool =
  p.pending.len > 0

proc run*(p: Publisher) {.async: (raises: [CancelledError]).} =
  ## Runs one loop per topic, started at evenly spread phases, until shutdown.
  var loops: seq[Future[void].Raising([CancelledError])]
  let period = nanoseconds(int64(1_000_000_000.0 / p.ratePerTopic))
  for i, topic in p.topics:
    loops.add(p.runTopic(topic, period * i div max(p.topics.len, 1)))
  loops.add(p.runSweeper())
  try:
    for f in loops:
      await f
  except CancelledError as e:
    for f in loops:
      await f.cancelAndWait()
    raise e
