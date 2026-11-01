import Foundation
import GRPCCore
import SwiftProtobuf

extension RPCWriter where Element == FPImageChunk {
    func upload(_ image: Data?) async throws {
        guard let image else { return }

        for chunk in image.imageChunks {
            try await write(chunk)
        }
    }
}
