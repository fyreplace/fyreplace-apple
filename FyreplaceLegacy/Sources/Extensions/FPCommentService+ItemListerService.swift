import GRPCCore

extension FPCommentService.Client: ItemListerService {
    typealias Item = FPComment
    typealias Items = FPComments

    func listItems(
        type: Int,
        requestProducer: @Sendable @escaping (RPCWriter<FPPage>) async throws -> Void,
        onResponse: @Sendable @escaping (FPComments) -> Void
    ) async throws {
        _ = try await list(requestProducer: requestProducer) { response in
            try await self.consume(response: response, onResponse: onResponse)
        }
    }
}
