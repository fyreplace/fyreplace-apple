import Foundation
import GRPCCore

@objc
protocol ItemRandomAccessListerProtocol: BaseListerProtocol {
    var totalCount: Int { get }

    func fetch(around position: Int)

    func insert(_ item: Any)

    func update(_ item: Any, at position: Int)
}

class ItemRandomAccessLister<Item, Items, Service>: ItemRandomAccessListerProtocol
    where Item: IdentifiableItem,
    Items: ItemRandomAccessBundle, Item == Items.Item,
    Service: ItemListerService, Item == Service.Item, Items == Service.Items
{
    let pageSize: UInt32 = 12
    var itemCount: Int { items.count }
    private(set) var items: [Int: Item] = [:]
    private(set) var totalCount = 0
    private var positions = NSMutableOrderedSet()
    private weak var delegate: ItemRandomAccessListerDelegate?
    private let service: Service
    private let contextId: Data
    private let type: Int
    private var task: Task<Void, Never>?
    private var pages: AsyncStream<FPPage>.Continuation?
    private var state = ItemsState.paused

    init(delegatingTo delegate: ItemRandomAccessListerDelegate?, using service: Service, contextId: Data, type: Int = 0) {
        self.delegate = delegate
        self.service = service
        self.contextId = contextId
        self.type = type
    }

    func startListing() {
        let header = FPHeader.with {
            $0.forward = true
            $0.size = pageSize
            $0.contextID = contextId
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
        let itemId = (item as! Item).id
        guard let position = (items.firstIndex { $0.1.id == itemId }) else { return -1 }
        return items[position].0
    }

    func fetch(around position: Int) {
        guard [.incomplete, .fetching].contains(state), let pages else { return }
        let pageStart = position - (position % Int(pageSize))
        positions.add(pageStart)

        if state == .incomplete {
            state = .fetching
            pages.yield(.with { $0.offset = UInt32(pageStart) })
        }
    }

    func insert(_ item: Any) {
        items[totalCount] = (item as! Item)
        totalCount += 1
    }

    func update(_ item: Any, at position: Int) {
        items[position] = (item as! Item)
    }

    private func onFetch(items: Items) {
        DispatchQueue.main.async { [self] in
            let position = positions.firstObject as! Int
            positions.removeObject(at: 0)

            for (i, item) in items.items.enumerated() {
                self.items[position + i] = item
            }

            let oldTotalCount = totalCount
            let newTotalCount = Int(items.count)
            totalCount = newTotalCount

            if let position = positions.firstObject as? Int, let pages {
                pages.yield(.with { $0.offset = UInt32(position) })
            } else {
                state = itemCount < totalCount ? .incomplete : .complete
            }

            delegate?.itemRandomAccessLister(
                self,
                didFetch: items.items.count,
                at: position,
                oldTotal: oldTotalCount,
                newTotal: newTotalCount
            )
        }
    }
}

protocol ItemRandomAccessBundle {
    associatedtype Item

    var items: [Item] { get }
    var count: UInt32 { get }
}

@objc
protocol ItemRandomAccessListerDelegate {
    func itemRandomAccessLister(_ itemLister: ItemRandomAccessListerProtocol, didFetch count: Int, at position: Int, oldTotal: Int, newTotal: Int)
}
