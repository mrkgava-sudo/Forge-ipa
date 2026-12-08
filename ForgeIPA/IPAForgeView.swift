import SwiftUI

private enum ForgePalette {
    static let background = Color(red: 0.055, green: 0.060, blue: 0.075)
    static let surface = Color(red: 0.105, green: 0.112, blue: 0.135)
    static let raised = Color(red: 0.145, green: 0.153, blue: 0.180)
    static let muted = Color(red: 0.53, green: 0.55, blue: 0.61)
    static let accent = Color(red: 0.77, green: 0.78, blue: 0.84)
}

private struct ForgeFile: Identifiable {
    let id = UUID()
    var name: String
    var contents: String
}

private struct ForgeProject: Identifiable {
    let id = UUID()
    var name: String
    var files: [ForgeFile]
}

struct ContentView: View {
    @State private var selectedTab = ForgeTab.projects
    @State private var projects = [
        ForgeProject(name: "MyFirstApp", files: [
            ForgeFile(name: "ContentView.swift", contents: """
            import SwiftUI

            struct ContentView: View {
                var body: some View {
                    VStack {
                        Text("Hello, IPA-forge!")
                    }
                }
            }
            """),
            ForgeFile(name: "App.swift", contents: "import SwiftUI\n\n@main\nstruct MyApp: App {\n    var body: some Scene {\n        WindowGroup { ContentView() }\n    }\n}"),
            ForgeFile(name: "Info.plist", contents: "<?xml version=\"1.0\" encoding=\"UTF-8\"?>")
        ])
    ]
    @State private var selectedProjectID: UUID?
    @State private var selectedFileID: UUID?
    @State private var showingNewProject = false
    @State private var showingNewFile = false
    @State private var showingBuildInfo = false
    @State private var newProjectName = ""
    @State private var newFileName = ""
    @State private var buildLog = "Ready.\nNo build has been started."

    private var selectedProjectIndex: Int? {
        projects.firstIndex { $0.id == selectedProjectID } ?? (projects.isEmpty ? nil : 0)
    }
    private var selectedFileIndex: Int? {
        guard let projectIndex = selectedProjectIndex else { return nil }
        return projects[projectIndex].files.firstIndex { $0.id == selectedFileID } ?? (projects[projectIndex].files.isEmpty ? nil : 0)
    }

    var body: some View {
        ZStack {
            ForgePalette.background.ignoresSafeArea()
            Group {
                switch selectedTab {
                case .projects: projectsScreen
                case .editor: editorScreen
                case .build: buildScreen
                case .settings: settingsScreen
                }
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { bottomBar }
        .preferredColorScheme(.dark)
        .tint(ForgePalette.accent)
        .onAppear {
            if selectedProjectID == nil { selectedProjectID = projects.first?.id }
            if selectedFileID == nil { selectedFileID = projects.first?.files.first?.id }
        }
        .sheet(isPresented: $showingNewProject) { newProjectSheet }
        .sheet(isPresented: $showingNewFile) { newFileSheet }
        .alert("Build engine", isPresented: $showingBuildInfo) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Интерфейс готов. Локальный компилятор ещё не подключён — IPA пока не создаётся.")
        }
    }

    private var projectsScreen: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                header
                HStack {
                    Text("Projects").font(.system(size: 29, weight: .bold))
                    Spacer()
                    Text("\(projects.count) PROJECT\(projects.count == 1 ? "" : "S")")
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .tracking(1).foregroundStyle(ForgePalette.muted)
                        .padding(.horizontal, 10).padding(.vertical, 7)
                        .background(ForgePalette.surface, in: Capsule())
                }
                ForEach(projects) { project in
                    projectCard(project)
                }
                Button { newProjectName = ""; showingNewProject = true } label: {
                    Label("New project", systemImage: "plus")
                        .font(.system(size: 15, weight: .medium))
                        .frame(maxWidth: .infinity).padding(.vertical, 15)
                        .background(ForgePalette.surface, in: RoundedRectangle(cornerRadius: 15))
                        .overlay(RoundedRectangle(cornerRadius: 15).stroke(Color.white.opacity(0.07)))
                }.buttonStyle(.plain)
                VStack(alignment: .leading, spacing: 10) {
                    sectionLabel("RECENT ACTIVITY")
                    Label("Workspace opened", systemImage: "clock")
                        .font(.system(size: 13)).foregroundStyle(ForgePalette.muted)
                }.padding(.top, 5)
            }.padding(.horizontal, 20).padding(.top, 16).padding(.bottom, 28)
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 13).fill(ForgePalette.raised)
                Image(systemName: "hammer.fill").font(.system(size: 19, weight: .semibold)).foregroundStyle(.white)
            }.frame(width: 43, height: 43)
            VStack(alignment: .leading, spacing: 2) {
                Text("IPA-forge").font(.system(size: 20, weight: .bold))
                Text("LOCAL DEVELOPMENT ENVIRONMENT")
                    .font(.system(size: 9, weight: .medium, design: .monospaced))
                    .tracking(0.8).foregroundStyle(ForgePalette.muted)
            }
            Spacer()
            HStack(spacing: 5) {
                Circle().fill(Color(red: 0.48, green: 0.75, blue: 0.58)).frame(width: 6, height: 6)
                Text("LOCAL").font(.system(size: 10, weight: .semibold, design: .monospaced))
            }.padding(.horizontal, 10).padding(.vertical, 7)
                .background(ForgePalette.surface, in: Capsule())
        }
    }

    private func projectCard(_ project: ForgeProject) -> some View {
        VStack(alignment: .leading, spacing: 13) {
            Button {
                selectedProjectID = project.id
                selectedFileID = project.files.first?.id
                selectedTab = .editor
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "folder.fill").font(.system(size: 23)).foregroundStyle(ForgePalette.accent)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(project.name).font(.system(size: 16, weight: .semibold)).foregroundStyle(.white)
                        Text("iOS Application · Swift").font(.system(size: 12)).foregroundStyle(ForgePalette.muted)
                    }
                    Spacer()
                    Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(ForgePalette.muted)
                }
            }.buttonStyle(.plain)
            Rectangle().fill(Color.white.opacity(0.07)).frame(height: 1)
            ForEach(project.files) { file in
                Button {
                    selectedProjectID = project.id
                    selectedFileID = file.id
                    selectedTab = .editor
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: file.name.hasSuffix(".plist") ? "doc.text" : "chevron.left.forwardslash.chevron.right")
                            .foregroundStyle(Color(red: 0.80, green: 0.68, blue: 0.48))
                        Text(file.name).font(.system(size: 13)).foregroundStyle(Color.white.opacity(0.82))
                        Spacer()
                        Image(systemName: "chevron.right").font(.system(size: 10)).foregroundStyle(ForgePalette.muted)
                    }.padding(.vertical, 3)
                }.buttonStyle(.plain)
            }
            Button {
                selectedProjectID = project.id
                showingNewFile = true
            } label: {
                Label("Add file", systemImage: "plus").font(.system(size: 12, weight: .medium)).foregroundStyle(ForgePalette.muted)
            }.buttonStyle(.plain).padding(.top, 2)
        }
        .padding(16)
        .background(ForgePalette.surface, in: RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.white.opacity(0.055)))
    }

    private var editorScreen: some View {
        VStack(spacing: 0) {
            screenHeader("Editor", subtitle: selectedProjectName)
            if let p = selectedProjectIndex, !projects[p].files.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 7) {
                        ForEach(projects[p].files) { file in
                            Button { selectedFileID = file.id } label: {
                                Text(file.name).font(.system(size: 12, weight: selectedFileID == file.id ? .semibold : .regular))
                                    .foregroundStyle(selectedFileID == file.id ? .white : ForgePalette.muted)
                                    .padding(.horizontal, 11).padding(.vertical, 9)
                                    .background(selectedFileID == file.id ? ForgePalette.raised : .clear, in: RoundedRectangle(cornerRadius: 9))
                            }.buttonStyle(.plain)
                        }
                        Button { showingNewFile = true } label: {
                            Image(systemName: "plus").font(.system(size: 13, weight: .semibold)).foregroundStyle(ForgePalette.muted).padding(9)
                        }.buttonStyle(.plain)
                    }.padding(.horizontal, 18).padding(.vertical, 10)
                }
                Rectangle().fill(Color.white.opacity(0.07)).frame(height: 1)
                if let f = selectedFileIndex {
                    TextEditor(text: Binding(
                        get: { projects[p].files[f].contents },
                        set: { projects[p].files[f].contents = $0 }
                    ))
                    .font(.system(size: 13, weight: .regular, design: .monospaced))
                    .scrollContentBackground(.hidden)
                    .foregroundStyle(Color(red: 0.80, green: 0.82, blue: 0.87))
                    .padding(12)
                    .background(ForgePalette.background)
                }
            } else {
                emptyState("No files yet", detail: "Add a file to start editing.", icon: "doc.badge.plus")
            }
        }
    }

    private var buildScreen: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                screenHeader("Build", subtitle: selectedProjectName)
                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        Text(selectedProjectName).font(.system(size: 16, weight: .semibold))
                        Spacer()
                        statusPill("NOT BUILT")
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Build progress").font(.system(size: 11)).foregroundStyle(ForgePalette.muted)
                            Spacer()
                            Text("—").font(.system(size: 11, design: .monospaced)).foregroundStyle(ForgePalette.muted)
                        }
                        Capsule().fill(ForgePalette.raised).frame(height: 5)
                    }
                    Button { showingBuildInfo = true } label: {
                        Label("Build IPA", systemImage: "hammer.fill")
                            .font(.system(size: 15, weight: .semibold))
                            .frame(maxWidth: .infinity).padding(.vertical, 15)
                            .background(Color.white.opacity(0.13), in: RoundedRectangle(cornerRadius: 12))
                    }.buttonStyle(.plain)
                }
                .padding(17).background(ForgePalette.surface, in: RoundedRectangle(cornerRadius: 18))
                VStack(alignment: .leading, spacing: 10) {
                    sectionLabel("BUILD OUTPUT")
                    Text(buildLog).font(.system(size: 12, design: .monospaced))
                        .foregroundStyle(ForgePalette.muted).frame(maxWidth: .infinity, alignment: .leading)
                        .padding(14).background(Color.black.opacity(0.28), in: RoundedRectangle(cornerRadius: 12))
                }
                Text("Build interface preview. Compilation is not connected yet.")
                    .font(.system(size: 11)).foregroundStyle(ForgePalette.muted)
            }.padding(.horizontal, 20).padding(.top, 16).padding(.bottom, 28)
        }
    }

    private var settingsScreen: some View {
        VStack(alignment: .leading, spacing: 20) {
            screenHeader("Settings", subtitle: "IPA-forge preferences")
            VStack(spacing: 0) {
                settingsRow("Build environment", value: "On device", icon: "cpu")
                Divider().overlay(Color.white.opacity(0.06))
                settingsRow("Appearance", value: "Dark", icon: "moon")
                Divider().overlay(Color.white.opacity(0.06))
                settingsRow("Version", value: "0.1 Preview", icon: "info.circle")
            }.padding(.horizontal, 15).background(ForgePalette.surface, in: RoundedRectangle(cornerRadius: 16))
            Spacer()
        }.padding(.horizontal, 20).padding(.top, 16)
    }

    private var bottomBar: some View {
        HStack(spacing: 0) {
            tabButton(.projects, title: "Projects", icon: "folder")
            tabButton(.editor, title: "Editor", icon: "chevron.left.forwardslash.chevron.right")
            tabButton(.build, title: "Build", icon: "hammer")
            tabButton(.settings, title: "Settings", icon: "gearshape")
        }
        .padding(.top, 11).padding(.bottom, 7)
        .background(.ultraThinMaterial)
        .overlay(alignment: .top) { Rectangle().fill(Color.white.opacity(0.07)).frame(height: 1) }
    }

    private func tabButton(_ tab: ForgeTab, title: String, icon: String) -> some View {
        Button { selectedTab = tab } label: {
            VStack(spacing: 5) {
                Image(systemName: icon).font(.system(size: 17, weight: .medium))
                Text(title).font(.system(size: 10, weight: .medium))
            }.foregroundStyle(selectedTab == tab ? .white : ForgePalette.muted)
                .frame(maxWidth: .infinity).contentShape(Rectangle())
        }.buttonStyle(.plain)
    }

    private func screenHeader(_ title: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title).font(.system(size: 29, weight: .bold))
                Spacer()
                if title == "Editor" {
                    Button { showingNewFile = true } label: {
                        Image(systemName: "plus").font(.system(size: 14, weight: .semibold))
                            .frame(width: 34, height: 34).background(ForgePalette.surface, in: Circle())
                    }.buttonStyle(.plain)
                }
            }
            Text(subtitle).font(.system(size: 12)).foregroundStyle(ForgePalette.muted)
        }.padding(.horizontal, 20).padding(.top, 16).padding(.bottom, 12)
    }

    private func sectionLabel(_ text: String) -> some View {
        Text(text).font(.system(size: 10, weight: .semibold, design: .monospaced))
            .tracking(1).foregroundStyle(ForgePalette.muted)
    }

    private func statusPill(_ text: String) -> some View {
        Text(text).font(.system(size: 9, weight: .semibold, design: .monospaced))
            .tracking(0.6).foregroundStyle(ForgePalette.muted)
            .padding(.horizontal, 9).padding(.vertical, 6)
            .background(ForgePalette.raised, in: Capsule())
    }

    private func settingsRow(_ title: String, value: String, icon: String) -> some View {
        HStack(spacing: 11) {
            Image(systemName: icon).foregroundStyle(ForgePalette.muted).frame(width: 20)
            Text(title).font(.system(size: 13))
            Spacer()
            Text(value).font(.system(size: 12)).foregroundStyle(ForgePalette.muted)
        }.padding(.vertical, 14)
    }

    private func emptyState(_ title: String, detail: String, icon: String) -> some View {
        VStack(spacing: 9) {
            Image(systemName: icon).font(.system(size: 30)).foregroundStyle(ForgePalette.muted)
            Text(title).font(.system(size: 16, weight: .semibold))
            Text(detail).font(.system(size: 12)).foregroundStyle(ForgePalette.muted)
        }.frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var newProjectSheet: some View {
        NavigationStack {
            Form {
                Section("Project name") {
                    TextField("MyApp", text: $newProjectName)
                        .textInputAutocapitalization(.never)
                }
            }
            .navigationTitle("New project")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { showingNewProject = false } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Create") {
                        let name = newProjectName.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !name.isEmpty else { return }
                        let project = ForgeProject(name: name, files: [])
                        projects.insert(project, at: 0)
                        selectedProjectID = project.id
                        selectedFileID = nil
                        showingNewProject = false
                    }.disabled(newProjectName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }.presentationDetents([.medium])
    }

    private var newFileSheet: some View {
        NavigationStack {
            Form {
                Section("File name") {
                    TextField("ContentView.swift", text: $newFileName)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }
            }
            .navigationTitle("New file")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { showingNewFile = false } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Create") {
                        guard let p = selectedProjectIndex else { return }
                        let name = newFileName.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !name.isEmpty else { return }
                        let file = ForgeFile(name: name, contents: "")
                        projects[p].files.append(file)
                        selectedFileID = file.id
                        selectedTab = .editor
                        newFileName = ""
                        showingNewFile = false
                    }.disabled(newFileName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || selectedProjectIndex == nil)
                }
            }
        }.presentationDetents([.medium])
    }

    private var selectedProjectName: String {
        guard let p = selectedProjectIndex else { return "No project selected" }
        return projects[p].name
    }
}

private enum ForgeTab {
    case projects, editor, build, settings
}
