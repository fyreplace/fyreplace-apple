import Foundation
import GRPCCore
import SwiftProtobuf

extension RPCWriter where Element == FPChapterImageUpdate {
    func upload(_ image: Data, for postId: Data, at position: Int) async throws {
        try await write(.with {
            $0.location = .with {
                $0.postID = postId
                $0.position = UInt32(position)
            }
        })

        for chunk in image.imageChunks {
            try await write(.with { $0.chunk = chunk })
        }
    }
}
