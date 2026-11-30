import Foundation

/// Bounded buffer for Core event batches polled by the app through `getEvents`.
final class EventBuffer {
    static let shared = EventBuffer()
    let streamID = UUID().uuidString

    private struct Batch {
        let seq: Int
        let data: String
        let bytes: Int
    }

    private let batchLimit = 512
    private let byteLimit = 1024 * 1024
    private let queue = DispatchQueue(
        label: (Bundle.main.bundleIdentifier ?? "flclash") + ".events")
    private var events: [Batch] = []
    private var nextSeq = 1
    private var bufferedBytes = 0
    private var droppedBatches = 0

    func append(_ data: String) {
        let bytes = data.utf8.count
        queue.sync {
            guard bytes <= byteLimit else {
                droppedBatches += 1
                return
            }

            var evicted = 0
            while events.count - evicted >= batchLimit || bufferedBytes + bytes > byteLimit {
                bufferedBytes -= events[evicted].bytes
                evicted += 1
            }
            events.removeFirst(evicted)
            droppedBatches += evicted
            events.append(Batch(seq: nextSeq, data: data, bytes: bytes))
            bufferedBytes += bytes
            nextSeq += 1
        }
    }

    /// The next poll confirms delivery. A response that is lost can be read again.
    func drain(after: Int) -> (events: [String], seq: Int) {
        queue.sync {
            let newest = nextSeq - 1
            if after <= newest {
                var acknowledged = 0
                for event in events.prefix(while: { $0.seq <= after }) {
                    bufferedBytes -= event.bytes
                    acknowledged += 1
                }
                events.removeFirst(acknowledged)
            }
            return (events.map(\.data), newest)
        }
    }

    var usage: (batches: Int, bytes: Int, dropped: Int) {
        queue.sync {
            (events.count, bufferedBytes, droppedBatches)
        }
    }

    func clear() {
        queue.sync {
            events.removeAll()
            bufferedBytes = 0
            droppedBatches = 0
        }
    }
}
