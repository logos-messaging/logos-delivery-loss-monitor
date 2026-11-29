version = "0.3.0"
author = "Logos"
description = "Message loss monitor client for Logos Delivery"
license = "MIT or Apache License 2.0"
srcDir = "src"
bin = @["lossmon_client"]

requires "nim == 2.2.12"

# logos-delivery master after v0.41.0
requires "https://github.com/logos-messaging/logos-delivery#686d3b78084fb567a288378b10297fd31a07de8f"

# Pins from logos-delivery's nimble.lock; a fresh resolve picks newer ones.
requires "https://github.com/arnetheduck/nim-sqlite3-abi#73cd0ae2a76e6255f5ccb2712a2d2fcd21c816fc"
requires "https://github.com/nitely/nim-regex#a0f1df6a6512340df9ababe59f55140c94a2200f"
requires "https://github.com/status-im/nim-bearssl#b6c9a38964a574f6bc51f69efaf8fb2fedea905e"
requires "https://github.com/status-im/nim-confutils#cdbac612f0f3d2883e959807d790658854e73cf2"
requires "https://github.com/status-im/nim-faststreams#5bdef9939b483435a61aa91a6422c1a9852127b4"
requires "https://github.com/status-im/nim-http-utils#97eafdb8852c52beeedcf49e1c8d16e4b559d331"
requires "https://github.com/status-im/nim-json-serialization#5bd1d25bf33ad63093dfd949435bc92d6d722a75"
requires "https://github.com/status-im/nim-leopard#3a24aa1f4b7ce227e8d30c51357ae241cf6b478d"
requires "https://github.com/status-im/nim-minilru#0debf0afa5be1cc1ce68a17de42bf95378780fba"
requires "https://github.com/status-im/nim-nat-traversal#860e18c37667b5dd005b94c63264560c35d88004"
requires "https://github.com/status-im/nim-serialization#b5473564e80a4908cf6c5a038e4c4a6ca7de2223"
requires "https://github.com/status-im/nim-snappy#a99d113197e81bf764a3b005b0ade3f9f3758069"
requires "https://github.com/status-im/nim-stew#6a930214323f48d879015a1d2d68db6ace3446fb"
requires "https://github.com/status-im/nim-taskpools#544f1c8d6aa53fee0c8c6bc489ab6cae52112f40"
requires "https://github.com/status-im/nim-toml-serialization#b5b387e6fb2a7cc75d54a269b07cc6218361bd46"
requires "https://github.com/status-im/nim-unittest2#19701632b4f287b3012a5e435a9d829b0f66c605"
requires "https://github.com/status-im/nim-zlib#7b1d6ed291df9fddcbb5cf16c1968c2b8c6e5a90"
requires "https://github.com/vacp2p/nim-boringssl#c3161dc2bda0bb6ca63a8b3b63a22889fd4b58e6"
