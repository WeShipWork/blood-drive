// The pages of Donor with rows: the table, the outline and the two lists for drag and drop.
import AppKit

struct Row { var name: String, type: String, units: Int }

func donorRows(_ count: Int = 500) -> [Row] {
    let types = ["A", "B", "AB", "O"]
    return (1...count).map { Row(name: String(format: "Donor %03d", $0), type: types[($0 - 1) % 4], units: $0 % 7) }
}

/// A row view name is the same for every row of a list. The log says which row it was.
func cell(_ text: String, editable: Bool = false) -> NSTableCellView {
    let c = NSTableCellView(), f = editable ? NSTextField(string: text) : NSTextField(labelWithString: text)
    f.isBordered = false; f.drawsBackground = false; f.isEditable = editable; f.lineBreakMode = .byTruncatingTail
    f.translatesAutoresizingMaskIntoConstraints = false
    c.addSubview(f); c.textField = f
    NSLayoutConstraint.activate([
        f.leadingAnchor.constraint(equalTo: c.leadingAnchor, constant: 2), f.trailingAnchor.constraint(equalTo: c.trailingAnchor, constant: -2),
        f.centerYAnchor.constraint(equalTo: c.centerYAnchor),
    ])
    return c
}

func column(_ id: String, _ title: String, _ width: CGFloat, sorts: Bool = false) -> NSTableColumn {
    let c = NSTableColumn(identifier: NSUserInterfaceItemIdentifier(id))
    c.title = title; c.width = width
    if sorts { c.sortDescriptorPrototype = NSSortDescriptor(key: id, ascending: true) }
    return c
}

final class DonorTable: NSObject, NSTableViewDataSource, NSTableViewDelegate, NSTextFieldDelegate {
    var rows = donorRows()
    let table = NSTableView()

    override init() {
        super.init()
        [column("name", "Name", 220, sorts: true), column("type", "Type", 80, sorts: true), column("units", "Units", 80, sorts: true)].forEach(table.addTableColumn)
        table.rowHeight = 22; table.allowsMultipleSelection = true; table.usesAlternatingRowBackgroundColors = true
        table.dataSource = self; table.delegate = self
        table.target = self; table.doubleAction = #selector(double)
        Kit.shared.name(table, "donors", "Donors")
        Kit.shared.watch(table) { [unowned table] in Array(table.selectedRowIndexes) }
    }

    func numberOfRows(in t: NSTableView) -> Int { rows.count }
    func tableView(_ t: NSTableView, viewFor c: NSTableColumn?, row: Int) -> NSView? {
        let r = rows[row]
        switch c?.identifier.rawValue {
        case "name":
            let v = cell(r.name, editable: true); v.textField?.delegate = self
            return v
        case "type": return cell(r.type)
        default: return cell(String(r.units))
        }
    }
    func tableViewSelectionDidChange(_ n: Notification) { Kit.shared.look() }
    func tableView(_ t: NSTableView, sortDescriptorsDidChange old: [NSSortDescriptor]) {
        guard let s = t.sortDescriptors.first, let key = s.key else { return }
        rows.sort { a, b in
            let less = key == "name" ? a.name < b.name : key == "type" ? (a.type, a.name) < (b.type, b.name) : (a.units, a.name) < (b.units, b.name)
            return less == s.ascending
        }
        t.reloadData()
        Kit.shared.control("sort", "donors", t.window, key, Fields([("ascending", s.ascending)]))
    }
    @objc private func double() {
        Kit.shared.control("double_click", "donors", table.window, nil, Fields([("row", table.clickedRow), ("column", table.clickedColumn)]))
    }

    /// Rename in place: the row changes only when editing ends.
    func controlTextDidEndEditing(_ n: Notification) {
        guard let f = n.object as? NSTextField else { return }
        rename(row: table.row(for: f), to: f.stringValue, reason: endReason(n))
    }
    func rename(row: Int, to name: String, reason: String) {
        guard rows.indices.contains(row) else { return }
        let old = rows[row].name
        rows[row].name = name
        Kit.shared.control(old == name ? "commit" : "rename", "donors", table.window, name, Fields([("row", row), ("old", old), ("reason", reason)]))
    }
}

final class Node {
    let name: String, children: [Node]
    init(_ name: String, _ children: [Node] = []) { self.name = name; self.children = children }
}

final class Storage: NSObject, NSOutlineViewDataSource, NSOutlineViewDelegate {
    let rooms = (1...3).map { r in Node("Room \(r)", (1...4).map { s in Node("Shelf \(r).\(s)", (1...5).map { Node("Bag \(r).\(s).\($0)") }) }) }
    let outline = NSOutlineView()

    override init() {
        super.init()
        let c = column("name", "Place", 300)
        outline.addTableColumn(c); outline.outlineTableColumn = c; outline.rowHeight = 22
        outline.dataSource = self; outline.delegate = self
        Kit.shared.name(outline, "storage", "Storage")
        Kit.shared.watch(outline) { [unowned outline] in outline.selectedRow < 0 ? "" : (outline.item(atRow: outline.selectedRow) as? Node)?.name ?? "" }
    }
    private func children(_ item: Any?) -> [Node] { (item as? Node)?.children ?? rooms }
    func outlineView(_ o: NSOutlineView, numberOfChildrenOfItem item: Any?) -> Int { children(item).count }
    func outlineView(_ o: NSOutlineView, child i: Int, ofItem item: Any?) -> Any { children(item)[i] }
    func outlineView(_ o: NSOutlineView, isItemExpandable item: Any) -> Bool { !children(item).isEmpty }
    func outlineView(_ o: NSOutlineView, viewFor c: NSTableColumn?, item: Any) -> NSView? { cell((item as? Node)?.name ?? "") }
    func outlineViewSelectionDidChange(_ n: Notification) { Kit.shared.look() }
    func outlineViewItemDidExpand(_ n: Notification) { note("expand", n) }
    func outlineViewItemDidCollapse(_ n: Notification) { note("collapse", n) }
    private func note(_ event: String, _ n: Notification) {
        Kit.shared.control(event, "storage", outline.window, (n.userInfo?["NSObject"] as? Node)?.name)
    }
}

/// One of the two lists. A row can move to the other list, and to another place in its own list.
final class DragList: NSObject, NSTableViewDataSource, NSTableViewDelegate {
    var items: [String]
    let id: String
    let table = NSTableView()
    /// Both lists. A drop takes the item out of the list that had it.
    var all: () -> [DragList] = { [] }

    init(_ id: String, _ label: String, _ items: [String]) {
        self.id = id; self.items = items
        super.init()
        table.addTableColumn(column("name", label, 180)); table.rowHeight = 26
        table.dataSource = self; table.delegate = self
        table.registerForDraggedTypes([.string]); table.setDraggingSourceOperationMask(.move, forLocal: true)
        Kit.shared.name(table, id, label)
        Kit.shared.watch(table) { [unowned self] in self.items }
    }
    func numberOfRows(in t: NSTableView) -> Int { items.count }
    func tableView(_ t: NSTableView, viewFor c: NSTableColumn?, row: Int) -> NSView? { cell(items[row]) }
    func tableView(_ t: NSTableView, pasteboardWriterForRow row: Int) -> NSPasteboardWriting? { items[row] as NSString }
    func tableView(_ t: NSTableView, draggingSession s: NSDraggingSession, willBeginAt p: NSPoint, forRowIndexes rows: IndexSet) {
        Kit.shared.control("drag_start", id, t.window, rows.map { items[$0] })
    }
    func tableView(_ t: NSTableView, draggingSession s: NSDraggingSession, endedAt p: NSPoint, operation o: NSDragOperation) {
        Kit.shared.control("drag_end", id, t.window, o == [] ? "none" : "moved")
    }
    func tableView(_ t: NSTableView, validateDrop info: NSDraggingInfo, proposedRow row: Int, proposedDropOperation op: NSTableView.DropOperation) -> NSDragOperation {
        t.setDropRow(row, dropOperation: .above); return .move
    }
    func tableView(_ t: NSTableView, acceptDrop info: NSDraggingInfo, row: Int, dropOperation op: NSTableView.DropOperation) -> Bool {
        guard let name = info.draggingPasteboard.string(forType: .string) else { return false }
        return move(name, to: row)
    }
    func move(_ name: String, to row: Int) -> Bool {
        guard let from = all().first(where: { $0.items.contains(name) }), let at = from.items.firstIndex(of: name) else { return false }
        from.items.remove(at: at)
        // The place moves up by one if the item left a row above it in this same list.
        let place = min(from === self && at < row ? row - 1 : row, items.count)
        items.insert(name, at: max(place, 0))
        from.table.reloadData(); table.reloadData()
        Kit.shared.look()
        Kit.shared.control("drop", id, table.window, name, Fields([("from", from.id), ("row", max(place, 0))]))
        return true
    }
}

/// Takes files that are dropped on it.
final class FileDrop: TopView {
    private(set) var paths: [String] = []
    override init(frame: NSRect) { super.init(frame: frame); registerForDraggedTypes([.fileURL]) }
    required init?(coder: NSCoder) { nil }
    override func draggingEntered(_ s: NSDraggingInfo) -> NSDragOperation { Kit.shared.control("drag_enter", "file-drop", window); return .copy }
    override func draggingExited(_ s: NSDraggingInfo?) { Kit.shared.control("drag_leave", "file-drop", window) }
    override func performDragOperation(_ s: NSDraggingInfo) -> Bool { take(s.draggingPasteboard) }
    func take(_ board: NSPasteboard) -> Bool {
        let urls = board.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL] ?? []
        guard !urls.isEmpty else { return false }
        paths = urls.map(\.path); needsDisplay = true
        Kit.shared.look()
        Kit.shared.control("drop", "file-drop", window, paths)
        return true
    }
    override func isAccessibilityElement() -> Bool { true }
    override func accessibilityRole() -> NSAccessibility.Role? { .group }
    override func accessibilityValue() -> Any? { paths.joined(separator: "\n") }
    override func draw(_ r: NSRect) {
        NSColor.systemGreen.withAlphaComponent(0.2).setFill(); bounds.fill()
        ((["Drop a file here"] + paths.map { ($0 as NSString).lastPathComponent }).joined(separator: "\n") as NSString)
            .draw(in: bounds.insetBy(dx: 8, dy: 8), withAttributes: [.foregroundColor: NSColor.labelColor])
    }
}

/// Gives a real file to a drag, so the file drop can be tested without Finder.
final class FileSource: TopView, NSDraggingSource {
    var file = URL(fileURLWithPath: "/")
    override func mouseDown(with e: NSEvent) {}
    override func mouseDragged(with e: NSEvent) {
        let i = NSDraggingItem(pasteboardWriter: file as NSURL)
        i.setDraggingFrame(bounds, contents: NSImage(systemSymbolName: "doc", accessibilityDescription: nil))
        beginDraggingSession(with: [i], event: e, source: self)
        Kit.shared.control("drag_start", "file-source", window, file.path)
    }
    func draggingSession(_ s: NSDraggingSession, sourceOperationMaskFor c: NSDraggingContext) -> NSDragOperation { .copy }
    func draggingSession(_ s: NSDraggingSession, endedAt p: NSPoint, operation o: NSDragOperation) {
        Kit.shared.control("drag_end", "file-source", window, o == [] ? "none" : "copied")
    }
    override func isAccessibilityElement() -> Bool { true }
    override func accessibilityRole() -> NSAccessibility.Role? { .image }
    override func draw(_ r: NSRect) {
        NSColor.systemOrange.withAlphaComponent(0.25).setFill(); bounds.fill()
        (file.lastPathComponent as NSString).draw(at: NSPoint(x: 8, y: 8), withAttributes: [.foregroundColor: NSColor.labelColor])
    }
}

extension Stage {
    private func rows(_ t: NSTableView, _ id: String, _ label: String) -> NSScrollView {
        let s = scroller(t, id, label, vertical: true, horizontal: false)
        return s
    }

    func table(_ p: TopView) {
        let d = DonorTable(); keep.append(d)
        p.put(rows(d.table, "donors-area", "Donors area"), 20, 16, 440, 400)
    }

    func outline(_ p: TopView) {
        let s = Storage(); keep.append(s)
        p.put(rows(s.outline, "storage-area", "Storage area"), 20, 16, 440, 400)
        s.outline.expandItem(s.rooms[0])
    }

    func drag(_ p: TopView) {
        let shelf = DragList("shelf", "Shelf", ["Bag A", "Bag B", "Bag C", "Bag D", "Bag E"]), fridge = DragList("fridge", "Fridge", ["Bag Z"])
        for l in [shelf, fridge] { l.all = { [unowned shelf, unowned fridge] in [shelf, fridge] } }
        keep += [shelf, fridge]
        p.put(rows(shelf.table, "shelf-area", "Shelf area"), 20, 16, 220, 200)
        p.put(rows(fridge.table, "fridge-area", "Fridge area"), 270, 16, 220, 200)
        let source = p.put(FileSource(), 20, 236, 220, 60)
        source.file = URL(fileURLWithPath: set.files).appendingPathComponent("donor-card.txt")
        if !FileManager.default.fileExists(atPath: source.file.path) { try? "Blood type O\n".write(to: source.file, atomically: true, encoding: .utf8) }
        kit.name(source, "file-source", "Donor card")
        let drop = p.put(FileDrop(frame: .zero), 270, 236, 220, 100)
        kit.name(drop, "file-drop", "File drop"); kit.watch(drop) { [unowned drop] in drop.paths }
    }
}
