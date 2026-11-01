import Combine
import Foundation

class UserViewModel: ViewModel {
    @IBOutlet
    weak var delegate: UserViewModelDelegate?

    @Published
    private(set) var user: FPUser?

    @Published
    private(set) var blocked = false

    @Published
    private(set) var banned = false

    func retrieve(id: Data) {
        let request = FPId.with { $0.id = id }
        Task { [weak self] in
            guard let self else { return }
            do {
                onRetrieve(try await userService.retrieve(request))
            } catch {
                delegate?.viewModel(self, didFailWithError: error)
            }
        }
    }

    func updateBlock(blocked: Bool) {
        let id = user!.profile.id
        let request = FPBlock.with {
            $0.id = id
            $0.blocked = blocked
        }
        Task { [weak self] in
            guard let self else { return }
            do {
                _ = try await userService.updateBlock(request)
                onBlockUpdate(id: id, blocked: blocked)
            } catch {
                delegate?.viewModel(self, didFailWithError: error)
            }
        }
    }

    func report() {
        let id = user!.profile.id
        let request = FPId.with { $0.id = id }
        Task { [weak self] in
            guard let self else { return }
            do {
                _ = try await userService.report(request)
                delegate?.userViewModel(self, didReport: id)
            } catch {
                delegate?.viewModel(self, didFailWithError: error)
            }
        }
    }

    func ban(for sentence: BanSentence) {
        let id = user!.profile.id
        let request = FPBanSentence.with {
            $0.id = id

            switch sentence {
            case .week: $0.days = 7
            case .month: $0.days = 30
            case .ever: break
            }
        }
        Task { [weak self] in
            guard let self else { return }
            do {
                _ = try await userService.ban(request)
                onBan(id: id)
            } catch {
                delegate?.viewModel(self, didFailWithError: error)
            }
        }
    }

    private func onRetrieve(_ user: FPUser) {
        self.user = user
        blocked = user.profile.isBlocked
        banned = user.profile.isBanned
    }

    private func onBlockUpdate(id: Data, blocked: Bool) {
        self.blocked = blocked
        delegate?.userViewModel(self, didUpdate: id, blocked: blocked)
    }

    private func onBan(id: Data) {
        banned = true
        delegate?.userViewModel(self, didBan: id)
    }
}

@objc
protocol UserViewModelDelegate: ViewModelDelegate {
    func userViewModel(_ viewModel: UserViewModel, didUpdate id: Data, blocked: Bool)

    func userViewModel(_ viewModel: UserViewModel, didReport id: Data)

    func userViewModel(_ viewModel: UserViewModel, didBan id: Data)
}

enum BanSentence {
    case week
    case month
    case ever
}
