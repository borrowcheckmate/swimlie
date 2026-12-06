import SwimlieCore
import SwiftUI

/// The first tab: what to swim next, a way to create today's swim, the last swim and the CSS pace.
struct TodayView: View {
    @ObservedObject var library: Library
    @SwiftUI.State private var path: [String] = todayDemoPath
    @SwiftUI.State private var onWatch: String? // id of the workout last sent to the watch
    @SwiftUI.State private var lastSwim: StoredSession?

    /// The active plan's first swim not swum yet, else the workout last sent to the watch.
    private var next: (id: String, workout: Workout, link: String, plan: String?)? {
        for p in library.plans {
            let ids = planWorkoutIds(p)
            if let i = ids.firstIndex(where: { !library.swum.contains($0) }) {
                return (ids[i], p.plan.weeks.flatMap(\.workouts)[i], "plan:\(p.id)", p.plan.name)
            }
        }
        return library.workouts.first { $0.id == onWatch }.map { ($0.id, $0.workout, "workout:\($0.id)", nil) }
    }

    private func send(_ id: String, _ workout: Workout) {
        do { try Sync.sendWorkout(StoredWorkout(id: id, createdAtMs: 0, updatedAtMs: 0, workout: workout)); onWatch = id } catch { library.error = error.localizedDescription }
    }

    var body: some View {
        NavigationStack(path: $path) {
            List {
                Section {
                    if let next {
                        NavigationLink(value: next.link) {
                            WorkoutRow(workout: next.workout, css: library.css, onWatch: onWatch == next.id, done: false, send: { send(next.id, next.workout) })
                        }
                    } else {
                        Text("Create a swim below, or import a plan in the Library.").foregroundStyle(.secondary)
                    }
                } header: {
                    Text("Next swim")
                } footer: {
                    if let plan = next?.plan { Text(plan) }
                }
                Section {
                    NavigationLink(value: "creator") {
                        HStack(spacing: 12) {
                            IconBadge(systemName: "wand.and.stars", metric: .distance)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Create today's swim").font(.headline)
                                Text("With the coach or AI, from your own instructions").font(.subheadline).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                if let lastSwim {
                    Section {
                        NavigationLink(value: "session:\(lastSwim.id)") { SessionRow(stored: lastSwim, css: library.css) }
                    } header: {
                        Text("Last swim")
                    } footer: {
                        Text("Open it for the details and an AI review.")
                    }
                }
                Section {
                    HStack(spacing: 12) {
                        IconBadge(systemName: "stopwatch", metric: .time)
                        Text("CSS pace").font(.headline)
                        Spacer()
                        if let css = library.css {
                            Text("\(clock(css)) /100 m").font(.system(.title3, design: .rounded).weight(.semibold)).foregroundStyle(Metric.time.color)
                        } else {
                            Text("Not set: swim the CSS test").font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                } footer: {
                    Text(String(localized: "Updated automatically after a CSS test swim.") + (BuildInfo.label.map { "\n\($0)" } ?? ""))
                }
            }
            .navigationTitle("Today")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink(value: "settings") { Label("Settings", systemImage: "gearshape") }
                }
            }
            .navigationDestination(for: String.self) { destination($0, library: library, path: $path) }
            .refreshable { reload() }
            .onAppear {
                reload()
                #if DEBUG
                if demoArg == "today", library.plans.isEmpty { library.importJSON(bundledText("plan-example", "json")) }
                #endif
            }
            .onReceive(NotificationCenter.default.publisher(for: Sync.changed)) { _ in reload() }
            .errorAlert($library.error)
        }
    }

    private func reload() {
        library.reload()
        onWatch = Sync.sentWorkoutId
        // 0 m swims (started and ended at once) are not worth showing, as in Progress.
        lastSwim = ((try? Sync.store?.listSessions()) ?? [])
            .filter { sessionSummary(session: $0.session, cssSPer100m: nil).distanceM > 0 }
            .max { $0.session.startedAtMs < $1.session.startedAtMs }
    }
}

/// The screens the Today and Library stacks push: "creator", "preview" (a generated swim or plan), "plan:<id>",
/// "workout:<id>", "session:<id>" and "settings".
@MainActor @ViewBuilder
func destination(_ value: String, library: Library, path: Binding<[String]>) -> some View {
    if value == "creator" {
        CreatorView(library: library, path: path)
    } else if value == "preview", let item = library.preview {
        GeneratedView(item: item, library: library) { path.wrappedValue = [] }
    } else if value == "settings" {
        SettingsView()
    } else if value.hasPrefix("session:") {
        SessionDetailView(id: String(value.dropFirst("session:".count)))
    } else if let p = library.plans.first(where: { "plan:\($0.id)" == value }) {
        PlanView(plan: p, library: library)
    } else if let w = library.workouts.first(where: { "workout:\($0.id)" == value }) {
        WorkoutDetail(workout: w.workout, css: library.css)
    }
}

#if DEBUG
/// `-demo settings-ai` opens Settings from Today.
private let todayDemoPath = demoArg == "settings-ai" ? ["settings"] : [String]()
#else
private let todayDemoPath = [String]()
#endif
