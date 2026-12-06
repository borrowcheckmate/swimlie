import SwimlieCore
import SwiftUI

@main
struct SwimlieApp: App {
    @StateObject private var receiver: Receiver // init activates WCSession at launch
    @StateObject private var library = Library()
    @SwiftUI.State private var selection = Tab.today

    enum Tab: Hashable { case today, library, progress }

    init() {
        let dir = URL.applicationSupportDirectory
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let store = try! Store.open(path: dir.appending(path: "swimlie.sqlite").path)
        Sync.store = store // before Receiver, which can get files
        Sync.seed(store, urls: Bundle.main.url(forResource: "css-test", withExtension: "json").map { [$0] } ?? [])
        _receiver = StateObject(wrappedValue: Receiver())
        #if DEBUG
        if UserDefaults.standard.string(forKey: "demo") == "swim", let store = Sync.store { Demo.seedFromTestData(store) }
        else if let d = UserDefaults.standard.string(forKey: "demo"), !d.hasSuffix("-empty"), let store = Sync.store { Demo.seed(store) }
        let demo = UserDefaults.standard.string(forKey: "demo")
        if let demo, demo != "today", demo != "settings-ai" { // demo screens of the Library tab, or of Progress
            let progress = demo == "history" || demo == "swim" || demo.hasPrefix("detail") || demo.hasPrefix("trends")
            _selection = SwiftUI.State(initialValue: progress ? .progress : .library)
        }
        #endif
    }

    var body: some Scene {
        WindowGroup {
            TabView(selection: $selection) {
                TodayView(library: library)
                    .tabItem { Label("Today", systemImage: "figure.pool.swim") }
                    .tag(Tab.today)
                LibraryView(library: library)
                    .tabItem { Label("Library", systemImage: "books.vertical") }
                    .tag(Tab.library)
                HistoryView()
                    .tabItem { Label("Progress", systemImage: "chart.xyaxis.line") }
                    .tag(Tab.progress)
            }
            .environmentObject(receiver)
            .onOpenURL { library.importFile($0); selection = .library }
            .preferredColorScheme(.dark)
            .tint(Metric.distance.color)
        }
    }
}

struct SwimFilesView: View {
    @ObservedObject var receiver: Receiver

    var body: some View {
        List {
            ForEach(receiver.files, id: \.self) { url in
                ShareLink(item: url) { Text(url.lastPathComponent) }
            }
        }
        .navigationTitle("Swim files")
        .refreshable { receiver.refresh() }
    }
}
