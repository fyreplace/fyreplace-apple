import GRPCCore

extension FPPostService.Client: ItemListerService {
    typealias Item = FPPost
    typealias Items = FPPosts

    func listItems(
        type: Int,
        requestProducer: @Sendable @escaping (RPCWriter<FPPage>) async throws -> Void,
        onResponse: @Sendable @escaping (FPPosts) -> Void
    ) async throws {
        switch type {
        case 1:
            _ = try await listOwnPosts(requestProducer: requestProducer) { response in
                try await self.consume(response: response, onResponse: onResponse)
            }

        case 2:
            _ = try await listDrafts(requestProducer: requestProducer) { response in
                try await self.consume(response: response, onResponse: onResponse)
            }

        default:
            _ = try await listArchive(requestProducer: requestProducer) { response in
                try await self.consume(response: response, onResponse: onResponse)
            }
        }
    }
}
