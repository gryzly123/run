import Foundation

/// Waits until the main queue has run everything enqueued so far, such as settings observers applying a change.
func settleMainQueue() async {
    await withCheckedContinuation { continuation in
        DispatchQueue.main.async { continuation.resume() }
    }
}
