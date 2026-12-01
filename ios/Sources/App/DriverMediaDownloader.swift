// SPDX-License-Identifier: GPL-2.0-or-later
import Foundation

final class DriverMediaDownloader: NSObject, URLSessionDownloadDelegate {
    private let onProgress: @MainActor (Int64, Int64) -> Void
    private var session: URLSession?
    private var downloadTask: URLSessionDownloadTask?
    private var continuation: CheckedContinuation<URL, Error>?
    private var destination: URL?
    private var retries = 0
    private var cancelled = false
    private let stateLock = NSLock()

    init(onProgress: @escaping @MainActor (Int64, Int64) -> Void) {
        self.onProgress = onProgress
    }

    func download(to destination: URL) async throws -> URL {
        try await withCheckedThrowingContinuation { continuation in
            self.continuation = continuation
            self.destination = destination
            let queue = OperationQueue()
            queue.maxConcurrentOperationCount = 1
            let session = URLSession(configuration: .default, delegate: self, delegateQueue: queue)
            self.session = session
            let task = session.downloadTask(with: Self.downloadURL)
            task.taskDescription = destination.path
            stateLock.lock()
            if cancelled {
                stateLock.unlock()
                session.invalidateAndCancel()
                continuation.resume(throwing: URLError(.cancelled))
                return
            }
            downloadTask = task
            stateLock.unlock()
            task.resume()
        }
    }

    func cancel() {
        stateLock.lock()
        cancelled = true
        let task = downloadTask
        stateLock.unlock()
        task?.cancel()
    }

    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest,
                    completionHandler: @escaping (URLRequest?) -> Void) {
        guard let url = request.url, url.scheme?.lowercased() == "http" else {
            completionHandler(request)
            return
        }
        guard url.host?.lowercased() == Self.downloadURL.host?.lowercased(),
              var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            completionHandler(nil)
            return
        }
        components.scheme = "https"
        var secureRequest = request
        secureRequest.url = components.url
        completionHandler(secureRequest.url == nil ? nil : secureRequest)
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask,
                    didWriteData bytesWritten: Int64, totalBytesWritten: Int64,
                    totalBytesExpectedToWrite: Int64) {
        Task { @MainActor in
            onProgress(totalBytesWritten, totalBytesExpectedToWrite)
        }
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask,
                    didFinishDownloadingTo location: URL) {
        guard let destinationPath = downloadTask.taskDescription else {
            finish(.failure(DriverMediaDownloadError.missingDestination))
            return
        }
        if let response = downloadTask.response as? HTTPURLResponse,
           !(200..<300).contains(response.statusCode) {
            finish(.failure(DriverMediaDownloadError.httpStatus(response.statusCode)))
            return
        }
        let destination = URL(fileURLWithPath: destinationPath)
        do {
            try FileManager.default.createDirectory(at: destination.deletingLastPathComponent(),
                                                    withIntermediateDirectories: true)
            try? FileManager.default.removeItem(at: destination)
            try FileManager.default.moveItem(at: location, to: destination)
            finish(.success(destination))
        } catch {
            finish(.failure(error))
        }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        if let error {
            let nsError = error as NSError
            if !isCancelled, retries < 5,
               let resumeData = nsError.userInfo[NSURLSessionDownloadTaskResumeData] as? Data,
               let destination, let session = self.session {
                retries += 1
                let retry = session.downloadTask(withResumeData: resumeData)
                retry.taskDescription = destination.path
                stateLock.lock()
                downloadTask = retry
                stateLock.unlock()
                retry.resume()
                return
            }
            finish(.failure(error))
        } else if continuation != nil {
            finish(.failure(URLError(.unknown)))
        }
    }

    private func finish(_ result: Result<URL, Error>) {
        guard let continuation else { return }
        self.continuation = nil
        stateLock.lock()
        downloadTask = nil
        stateLock.unlock()
        destination = nil
        session?.finishTasksAndInvalidate()
        session = nil
        continuation.resume(with: result)
    }

    private var isCancelled: Bool {
        stateLock.lock()
        defer { stateLock.unlock() }
        return cancelled
    }

    private static let downloadURL = URL(
        string: "https://fedorapeople.org/groups/virt/virtio-win/direct-downloads/latest-virtio/virtio-win.iso"
    )!
}

private enum DriverMediaDownloadError: LocalizedError {
    case missingDestination
    case httpStatus(Int)

    var errorDescription: String? {
        switch self {
        case .missingDestination:
            return "The driver download could not be saved."
        case .httpStatus(let status):
            return "The driver download server returned HTTP \(status)."
        }
    }
}
