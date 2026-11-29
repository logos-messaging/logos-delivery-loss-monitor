{.used.}

import std/strutils
import results, unittest2
import ../src/pending

func entry(sendAt: int64 = 1000): PendingSend =
  PendingSend(probeId: "0x" & "11".repeat(16), topic: "/t", sendAtMs: sendAt)

func ev(kind: PendingEventKind, at: int64, error = ""): SendEvent =
  SendEvent(kind: kind, error: error, atMs: at)

suite "pending sends":
  test "a propagated event settles the send":
    var p = PendingSends.init(10, 15)
    p.register("0xaa", entry())
    let o = p.onEvent("0xaa", ev(PendingEventKind.Propagated, 1500))
    check o.isSome()
    check o.get().outcome == "propagated"
    check o.get().hash == "0xaa"
    check o.get().atMs == 1500
    check o.get().sendAtMs == 1000
    check p.len == 0

  test "sent and failed events map to their outcomes":
    var p = PendingSends.init(10, 15)
    p.register("0xaa", entry())
    check p.onEvent("0xaa", ev(PendingEventKind.Sent, 1500)).get().outcome == "sent"
    p.register("0xbb", entry())
    let failed = p.onEvent("0xbb", ev(PendingEventKind.Failed, 1500, error = "boom"))
    check failed.get().outcome == "error"
    check failed.get().error == "boom"

  test "the first settling event wins and later ones are ignored":
    var p = PendingSends.init(10, 15)
    p.register("0xaa", entry())
    check p.onEvent("0xaa", ev(PendingEventKind.Propagated, 1500)).isSome()
    check p.onEvent("0xaa", ev(PendingEventKind.Sent, 1600)).isNone()
    check p.len == 0

  test "an event for an unknown hash is ignored":
    var p = PendingSends.init(10, 15)
    check p.onEvent("0xaa", ev(PendingEventKind.Propagated, 1500)).isNone()
    check p.len == 0

  test "an outcome is never earlier than the send":
    var p = PendingSends.init(10, 15)
    p.register("0xaa", entry(5000))
    check p.onEvent("0xaa", ev(PendingEventKind.Sent, 4000)).get().atMs == 5000

  test "the table reports full at capacity":
    var p = PendingSends.init(2, 15)
    p.register("0xaa", entry())
    check not p.isFull()
    p.register("0xbb", entry())
    check p.isFull()

  test "an old send times out":
    var p = PendingSends.init(10, 15)
    p.register("0xaa", entry(1000))
    let swept = p.sweep(1000 + 15_000 + OutcomeGraceMs + 1)
    check swept.len == 1
    check swept[0].outcome == "timeout"
    check swept[0].hash == "0xaa"
    check p.len == 0

  test "a recent send is left alone":
    var p = PendingSends.init(10, 15)
    p.register("0xaa", entry(1000))
    check p.sweep(2000).len == 0
    check p.len == 1
