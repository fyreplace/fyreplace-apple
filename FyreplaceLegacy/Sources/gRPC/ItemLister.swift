import Foundation
import GRPCCore

@objc
protocol ItemListerProtocol: BaseListerProtocol {
    var manuallyAddedCount: Int { get }

    func reset()

    func fetchMore()

    func insert(_ item: Any, at position: Int)

    func update(_ item: Any, at position: Int)

    func remove(at position: Int)
}

class ItemLister<Item, Items, Service>: ItemListerProtocol
    where Item: IdentifiableItem,
    Items: ItemBundle, Item == Items.Item,
    Service: ItemListerService, Item == Service.Item, Items == Service.Items
{
    let pageSize: UInt32 = 12
    var itemCount: Int { items.count }
    private(set) var items: [Item] = []
    private(set) var manuallyAddedCount = 0
    private weak var delegate: ItemListerDelegate?
    private let service: Service
    private let forward: Bool
    private let type: Int
    private var task: Task<Void, Never>?
    private var pages: AsyncStream<FPPage>.Continuation?
    private var nextCursor = FPCursor.with { $0.isNext = true }
    private var state = ItemsState.paused

    init(delegatingTo delegate: ItemListerDelegate?, using service: Service, forward: Bool, type: Int = 0) {
        self.delegate = delegate
        self.service = service
        self.forward = forward
        self.type = type
    }

    deinit {
        stopListing()
    }

    func startListing() {
        let header = FPHeader.with {
            $0.forward = forward
            $0.size = pageSize
        }
        let stream = AsyncStream<FPPage> { [weak self] in self?.pages = $0 }

        if state == .paused {
            state = .incomplete
        }

        task = Task { [weak self] in
            guard let self else { return }
            try? await service.listItems(type: type) { writer in
                try await writer.write(.with { $0.header = header })
                for try await page in stream {
                    try await writer.write(page)
                }
            } onResponse: { items in
                self.onFetch(items: items)
            }
        }
    }

    func stopListing() {
        if state != .complete {
            state = .paused
        }

        pages?.finish()
        pages = nil
    }

    func getPosition(for item: Any) -> Int {
        let itemId = (item as! IdentifiableItem).id
        return items.firstIndex { $0.id == itemId } ?? -1
    }

    func reset() {
        items.removeAll()
        nextCursor = .with { $0.isNext = true }
        manuallyAddedCount = 0

        if state != .paused {
            state = .incomplete
        }
    }

    func fetchMore() {
        guard state == .incomplete, let pages else { return }
        state = .fetching
        pages.yield(.with { $0.cursor = nextCursor })
    }

    func insert(_ item: Any, at position: Int) {
        items.insert(item as! Item, at: position)
        manuallyAddedCount += 1
    }

    func update(_ item: Any, at position: Int) {
        items[position] = item as! Item
    }

    func remove(at position: Int) {
        items.remove(at: position)
        manuallyAddedCount -= 1

        if itemCount <= pageSize {
            fetchMore()
        }
    }

    private func onFetch(items: Items) {
        DispatchQueue.main.async { [self] in
            guard state == .fetching else { return }
            self.items.append(contentsOf: items.items)
            nextCursor = items.next
            state = items.hasNext ? .incomplete : .complete
            delegate?.itemLister(self, didFetch: items.items.count)
        }
    }
}

enum ItemsState {
    case incomplete
    case complete
    case fetching
    case paused
}

protocol IdentifiableItem {
    var id: Data { get }
}

protocol ItemBundle {
    associatedtype Item

    var items: [Item] { get }
    var previous: FPCursor { get }
    var hasPrevious: Bool { get }
    var next: FPCursor { get }
    var hasNext: Bool { get }
}

protocol ItemListerService {
    associatedtype Item
    associatedtype Items

    func listItems(
        type: Int,
        requestProducer: @Sendable @escaping (RPCWriter<FPPage>) async throws -> Void,
        onResponse: @Sendable @escaping (Items) -> Void
    ) async throws
}

extension ItemListerService {
    func consume(
        response: StreamingClientResponse<Items>,
        onResponse: @Sendable @escaping (Items) -> Void
    ) async throws {
        for try await items in response.messages {
            onResponse(items)
        }
    }
}

@objc
protocol ItemListerDelegate {
    func itemLister(_ itemLister: ItemListerProtocol, didFetch count: Int)
}
