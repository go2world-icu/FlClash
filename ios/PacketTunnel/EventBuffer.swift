import Foundation

/// Bounded buffer for Core event batches polled by the app through `getEvents`.
final class EventBuffer: @unchecked Sendable {
    static let shared = EventBuffer()
    let streamID = UUID().uuidString

    private struct Batch {
        let seq: Int
        let data: String
        let bytes: Int
    }

    private final class Waiter {
        let after: Int
        let continuation: CheckedContinuation<(events: [String], seq: Int), Never>
        var timeout: DispatchWorkItem?

        init(
            after: Int,
            continuation: CheckedContinuation<(events: [String], seq: Int), Never>
        ) {
            self.after = after
            self.continuation = continuation
        }
    }

    private final class CancellationFlag: @unchecked Sendable {
        private let lock = NSLock()
        private var cancelled = false

        func markCancelled() {
            lock.lock()
            cancelled = true
            lock.unlock()
        }

        var isCancelled: Bool {
            lock.lock()
            defer { lock.unlock() }
            return cancelled
        }
    }

    private let batchLimit = 512
    private let byteLimit = 1024 * 1024
    private let queue = DispatchQueue(
        label: (Bundle.main.bundleIdentifier ?? "flclash") + ".events")
    private var events: [Batch] = []
    private var nextSeq = 1
    private var bufferedBytes = 0
    private var droppedBatches = 0
    private var waiters: [UUID: Waiter] = [:]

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
            wakeWaiterLocked()
        }
    }

    /// The next poll confirms delivery. A response that is lost can be read again.
    func drain(after: Int) -> (events: [String], seq: Int) {
        queue.sync { drainLocked(after: after) }
    }

    private func drainLocked(after: Int) -> (events: [String], seq: Int) {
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

    private func wakeWaiterLocked() {
        let ready = waiters.filter { entry in
            events.contains(where: { $0.seq > entry.value.after })
        }
        for (id, waiter) in ready {
            waiters.removeValue(forKey: id)
            waiter.timeout?.cancel()
            waiter.continuation.resume(
                returning: drainLocked(after: waiter.after))
        }
    }

    private func finishWaiterLocked(_ id: UUID) {
        guard let waiter = waiters.removeValue(forKey: id) else { return }
        waiter.timeout?.cancel()
        waiter.continuation.resume(
            returning: drainLocked(after: waiter.after))
    }

    /// Long-poll wait used by `getEvents`; the app keeps one request open on
    /// the service channel and resumes as soon as an event arrives.
    func waitForEvents(
        after: Int,
        timeout: TimeInterval
    ) async -> (events: [String], seq: Int) {
        let id = UUID()
        let flag = CancellationFlag()
        let wait = max(timeout, 0)
        return await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                queue.async {
                    let immediate = self.drainLocked(after: after)
                    if flag.isCancelled || !immediate.events.isEmpty || wait <= 0 {
                        continuation.resume(returning: immediate)
                        return
                    }
                    let waiter = Waiter(after: after, continuation: continuation)
                    let deadline = DispatchWorkItem { [weak self] in
                        self?.finishWaiterLocked(id)
                    }
                    waiter.timeout = deadline
                    self.waiters[id] = waiter
                    self.queue.asyncAfter(deadline: .now() + wait, execute: deadline)
                }
            }
        } onCancel: {
            flag.markCancelled()
            queue.async { self.finishWaiterLocked(id) }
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
            let pending = waiters
            waiters.removeAll()
            for (_, waiter) in pending {
                waiter.timeout?.cancel()
                waiter.continuation.resume(
                    returning: drainLocked(after: waiter.after))
            }
        }
    }
}
