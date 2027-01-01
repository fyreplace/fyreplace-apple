import Foundation
import GRPCCore

class FeedViewModel: ViewModel {
    @IBOutlet
    weak var delegate: FeedViewModelDelegate?

    private var task: Task<Void, Never>?
    private var votes: AsyncStream<FPVote>.Continuation?
    private var posts: [FPPost] = []
    private var stalePostIds = Set<Data>()

    func post(at position: Int) -> FPPost? {
        return posts[position, default: nil]
    }

    func startListing() {
        stalePostIds = .init(posts.map(\.id))
        let stream = AsyncStream<FPVote> { [weak self] in self?.votes = $0 }
        task = Task { [weak self] in
            guard let self else { return }
            do {
                try await postService.listFeed { writer in
                    for try await vote in stream {
                        try await writer.write(vote)
                    }
                } onResponse: { response in
                    do {
                        for try await post in response.messages {
                            self.onPost(post)
                        }
                    } catch is CancellationError {
                        return
                    } catch {
                        self.delegate?.viewModel(self, didFailWithError: error)
                    }

                    self.pruneStalePosts(before: self.posts.count)
                    self.delegate?.didFinishListing(self)
                }
            } catch is CancellationError {
                return
            } catch {
                self.delegate?.viewModel(self, didFailWithError: error)
            }
        }
    }

    func stopListing() {
        votes?.finish()
        votes = nil
        task?.cancel()
        task = nil
    }

    func refresh() {
        stopListing()
        startListing()
    }

    func vote(spread: Bool, at position: Int) {
        let postId = posts[position].id
        votes?.yield(.with {
            $0.postID = postId
            $0.spread = spread
        })
        posts.removeAll { $0.id == postId }
        delegate?.feedViewModel(self, didDismissPostAtPosition: position)
    }

    private func onPost(_ post: FPPost) {
        if let position = posts.firstIndex(where: { $0.id == post.id }) {
            if post != posts[position] {
                posts[position] = post
                delegate?.feedViewModel(self, didUpdatePostAtPosition: position)
            }

            stalePostIds.remove(post.id)
            pruneStalePosts(before: position)
        } else {
            posts.append(post)
            delegate?.feedViewModel(self, didReceivePostAtPosition: posts.count - 1)
            pruneStalePosts(before: posts.count)
        }
    }

    private func pruneStalePosts(before index: Int) {
        for i in (0 ..< index).reversed() where stalePostIds.contains(posts[i].id) {
            stalePostIds.remove(posts.remove(at: i).id)
            delegate?.feedViewModel(self, didDismissPostAtPosition: i)
        }
    }
}

@objc
protocol FeedViewModelDelegate: ViewModelDelegate {
    func feedViewModel(_ viewModel: FeedViewModel, didReceivePostAtPosition position: Int)

    func feedViewModel(_ viewModel: FeedViewModel, didUpdatePostAtPosition position: Int)

    func feedViewModel(_ viewModel: FeedViewModel, didDismissPostAtPosition position: Int)

    func didFinishListing(_ viewModel: FeedViewModel)
}
