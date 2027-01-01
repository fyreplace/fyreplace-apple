import Combine
import Foundation
import GRPCNIOTransportHTTP2

class PostViewModel: ViewModel {
    @IBOutlet
    weak var delegate: PostViewModelDelegate?

    @Published
    var post = FPPost()

    private lazy var commentLister = ItemRandomAccessLister<FPComment, FPComments, FPCommentService.Client<HTTP2ClientTransport.TransportServices>>(
        delegatingTo: delegate,
        using: self.commentService,
        contextId: post.id
    )
    private var acknowledgedPosition = -1

    func retrieve(id: Data) {
        let request = FPId.with { $0.id = id }
        Task { [weak self] in
            guard let self else { return }
            do {
                onRetrieve(try await postService.retrieve(request))
            } catch {
                delegate?.viewModel(self, didFailWithError: error)
            }
        }
    }

    func updateSubscription(subscribed: Bool) {
        let request = FPSubscription.with {
            $0.id = post.id
            $0.subscribed = subscribed
        }
        Task { [weak self] in
            guard let self else { return }
            do {
                _ = try await postService.updateSubscription(request)
                onUpdateSubscription(subscribed)
            } catch {
                delegate?.viewModel(self, didFailWithError: error)
            }
        }
    }

    func report() {
        let request = FPId.with { $0.id = post.id }
        Task { [weak self] in
            guard let self else { return }
            do {
                _ = try await postService.report(request)
                delegate?.postViewModel(self, didReport: post.id)
            } catch {
                delegate?.viewModel(self, didFailWithError: error)
            }
        }
    }

    func delete() {
        let request = FPId.with { $0.id = post.id }
        Task { [weak self] in
            guard let self else { return }
            do {
                _ = try await postService.delete(request)
                delegate?.postViewModel(self, didDelete: post.id)
            } catch {
                delegate?.viewModel(self, didFailWithError: error)
            }
        }
    }

    func reportComment(at position: Int, onCompletion completion: @escaping (Bool) -> Void) {
        guard let comment = comment(at: position) else { return }
        let request = FPId.with { $0.id = comment.id }
        Task { [weak self] in
            guard let self else { return }
            do {
                _ = try await commentService.report(request)
                delegate?.postViewModel(self, didReportCommentAtPosition: position, inside: post.id) { completion(true) }
            } catch {
                delegate?.viewModel(self, didFailWithError: error)
                completion(false)
            }
        }
    }

    func deleteComment(at position: Int, onCompletion completion: @escaping (Bool) -> Void) {
        guard let comment = comment(at: position) else { return }
        let request = FPId.with { $0.id = comment.id }
        Task { [weak self] in
            guard let self else { return }
            do {
                _ = try await commentService.delete(request)
                delegate?.postViewModel(self, didDeleteCommentAtPosition: position, inside: post.id) { completion(true) }
            } catch {
                delegate?.viewModel(self, didFailWithError: error)
                completion(false)
            }
        }
    }

    func acknowledgeComment(at position: Int) {
        guard position > acknowledgedPosition,
              let comment = comment(at: position)
        else { return }

        acknowledgedPosition = position
        NotificationCenter.default.post(
            name: FPComment.wasSeenNotification,
            object: self,
            userInfo: [
                "id": comment.id,
                "postId": post.id,
                "commentsLeft": lister.totalCount - 1 - position,
            ]
        )
    }

    func comment(at position: Int) -> FPComment? {
        return commentLister.items[position]
    }

    func makeDeletedComment(fromPosition position: Int) -> FPComment? {
        guard var comment = comment(at: position) else { return nil }
        comment.isDeleted = true
        comment.text = ""
        return comment
    }

    private func onRetrieve(_ post: FPPost) {
        self.post = post
        acknowledgedPosition = Int(post.commentsRead) - 1
        delegate?.postViewModel(self, didRetrieve: post.id)
    }

    private func onUpdateSubscription(_ subscribed: Bool) {
        post.isSubscribed = subscribed
        post.commentsRead = subscribed ? post.commentCount : 0
        delegate?.postViewModel(self, didUpdate: post.id, subscribed: subscribed)
    }
}

extension PostViewModel: ItemRandomAccessListViewDelegate {
    var lister: ItemRandomAccessListerProtocol { commentLister }

    func itemRandomAccessListView(_ listViewController: ItemRandomAccessListViewController, itemPreviewTypeAtPosition position: Int) -> String {
        return itemRandomAccessListView(listViewController, hasItemAtPosition: position) ? "Comment" : "Loader"
    }

    func itemRandomAccessListView(_ listViewController: ItemRandomAccessListViewController, hasItemAtPosition position: Int) -> Bool {
        return comment(at: position) != nil
    }
}

@objc
protocol PostViewModelDelegate: ViewModelDelegate, ItemRandomAccessListerDelegate {
    func postViewModel(_ viewModel: PostViewModel, didRetrieve id: Data)

    func postViewModel(_ viewModel: PostViewModel, didUpdate id: Data, subscribed: Bool)

    func postViewModel(_ viewModel: PostViewModel, didReport id: Data)

    func postViewModel(_ viewModel: PostViewModel, didDelete id: Data)

    func postViewModel(_ viewModel: PostViewModel, didReportCommentAtPosition position: Int, inside id: Data, onCompletion handler: @escaping () -> Void)

    func postViewModel(_ viewModel: PostViewModel, didDeleteCommentAtPosition position: Int, inside id: Data, onCompletion handler: @escaping () -> Void)
}
