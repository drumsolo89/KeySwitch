import Darwin
import Foundation

final class ApplicationInstanceLock {
    private let lockFileURL: URL
    private var descriptor: Int32 = -1

    init(identifier: String = "pro.jarvise.keyswitch") {
        let filename = "\(identifier).\(getuid()).lock"
        lockFileURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(filename)
    }

    func acquire() -> Bool {
        if descriptor >= 0 {
            return true
        }

        let fileDescriptor = open(
            lockFileURL.path,
            O_CREAT | O_RDWR,
            S_IRUSR | S_IWUSR
        )
        guard fileDescriptor >= 0 else {
            return false
        }
        guard flock(fileDescriptor, LOCK_EX | LOCK_NB) == 0 else {
            close(fileDescriptor)
            return false
        }

        descriptor = fileDescriptor
        return true
    }

    func release() {
        guard descriptor >= 0 else {
            return
        }
        flock(descriptor, LOCK_UN)
        close(descriptor)
        descriptor = -1
    }

    deinit {
        release()
    }
}
