import Foundation
import VNKeyCore

// Simulate a failed upload followed by a successful save of sync-known.json.
let item = ClipItem(kind: .text, text: "synthetic", date: Date())
let first = ClipSync.reconcile(local: [item], remote: [], known: [])
let next = ClipSync.reconcile(local: [item], remote: [], known: first.known)
print("uploads", first.upload.count, "known", first.known.count, "next local deletions", next.deleteLocal.count)
