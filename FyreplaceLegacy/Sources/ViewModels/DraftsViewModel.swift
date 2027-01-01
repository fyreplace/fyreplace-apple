import Combine
import Foundation
import GRPCNIOTransportHTTP2
import SwiftProtobuf

class DraftsViewModel: ViewModel {
    @IBOutlet
    weak var delegate: DraftsViewModelDelegate?

    @Published
    private(set) var isLoading = false

    private lazy var draftLister = ItemLister<FPPost, FPPosts, FPPostService.Client<HTTP2ClientTransport.TransportServices>>(
        delegatingTo: delegate,
        using: postService,
        forward: false,
        type: 2
    )

    func draft(at position: Int) -> FPPost {
        return draftLister.items[position]
    }

    func create() {
        isLoading = true
        let request = Google_Protobuf_Empty()
        Task { [weak self] in
            guard let self else { return }
            do {
                let postId = try await postService.create(request)
                onCreate(postId)
            } catch {
                onError(error)
            }
        }
    }

    func delete(_ postId: Data, at position: Int, onCompletion completion: @escaping (Bool) -> Void) {
        let request = FPId.with { $0.id = postId }
        Task { [weak self] in
            guard let self else { return }
            do {
                _ = try await postService.delete(request)
                delegate?.draftsViewModel(self, didDelete: postId, at: position) { completion(true) }
            } catch {
                onError(error)
                completion(false)
            }
        }
    }

    private func onCreate(_ postId: FPId) {
        isLoading = false
        delegate?.draftsViewModel(self, didCreate: postId.id)
    }

    private func onError(_ error: Error) {
        isLoading = false
        delegate?.viewModel(self, didFailWithError: error)
    }
}

extension DraftsViewModel: ItemListViewDelegate {
    var lister: ItemListerProtocol { draftLister }

    func itemListView(_ listViewController: ItemListViewController, itemPreviewTypeAtPosition position: Int) -> String {
        guard let chapter = draft(at: position).chapters.first else { return "Empty" }
        return chapter.hasImage ? "Image" : "Text"
    }
}

@objc
protocol DraftsViewModelDelegate: ViewModelDelegate, ItemListerDelegate {
    func draftsViewModel(_ viewModel: DraftsViewModel, didCreate id: Data)

    func draftsViewModel(_ viewModel: DraftsViewModel, didDelete id: Data, at position: Int, onCompletion handler: @escaping () -> Void)
}
