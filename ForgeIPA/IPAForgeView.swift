import SwiftUI
import UniformTypeIdentifiers
import UIKit

private enum ForgePalette {
    static let background = Color(red: 0.055, green: 0.060, blue: 0.075)
    static let surface = Color(red: 0.105, green: 0.112, blue: 0.135)
    static let raised = Color(red: 0.145, green: 0.153, blue: 0.180)
    static let muted = Color(red: 0.53, green: 0.55, blue: 0.61)
    static let accent = Color(red: 0.77, green: 0.78, blue: 0.84)
}

struct ContentView: View {
    @StateObject private var workspace = ForgeWorkspace()
    @State private var selectedTab: ForgeTab = .projects
    @State private var selectedProjectID: UUID?
    @State private var selectedPath: String?
    @State private var newItemParent = ""
    @State private var showingNewProject = false
    @State private var showingNewItem = false
    @State private var showingAppImporter = false
    @State private var showingFileImporter = false
    @State private var newName = ""
    @State private var createDirectory = false
    @State private var importedAppURL: URL?
    @State private var outputURL: URL?
    @State private var isBuilding = false
    @State private var buildLog = ["Workspace готов.", "Проекты хранятся локально на устройстве."]
    @State private var showError = false
    @State private var errorText = ""

    private var selectedProject: ForgeProject? {
        workspace.projects.first { $0.id == selectedProjectID } ?? workspace.projects.first
    }
    private var projectNodes: [ForgeNode] {
        guard let project = selectedProject else { return [] }
        return workspace.nodes(in: project)
    }
    private var selectedNode: ForgeNode? {
        projectNodes.first { $0.path == selectedPath && !$0.isDirectory }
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
            if selectedProjectID == nil { selectedProjectID = workspace.projects.first?.id }
            if selectedPath == nil { selectedPath = projectNodes.first(where: { !$0.isDirectory })?.path }
        }
        .onChange(of: workspace.projects) { projects in
            if !projects.contains(where: { $0.id == selectedProjectID }) {
                selectedProjectID = projects.first?.id
                selectedPath = nil
            }
        }
        .sheet(isPresented: $showingNewProject) { newProjectSheet }
        .sheet(isPresented: $showingNewItem) { newItemSheet }
        .fileImporter(isPresented: $showingAppImporter, allowedContentTypes: [.folder], allowsMultipleSelection: false) { result in
            switch result {
            case .success(let urls):
                guard let url = urls.first else { return }
                do {
                    importedAppURL = try workspace.stageApp(url)
                    addBuildLog("Импортировано готовое приложение: \(url.lastPathComponent)")
                } catch { presentError(error) }
            case .failure(let error): presentError(error)
            }
        }
        .fileImporter(isPresented: $showingFileImporter, allowedContentTypes: [.item, .data], allowsMultipleSelection: false) { result in
            switch result {
            case .success(let urls):
                guard let url = urls.first, let project = selectedProject else { return }
                do {
                    try workspace.importFile(url, into: project)
                    selectedPath = url.lastPathComponent
                    addBuildLog("Файл добавлен в проект: \(url.lastPathComponent)")
                } catch { presentError(error) }
            case .failure(let error): presentError(error)
            }
        }
        .alert("IPA-forge", isPresented: $showError) {
            Button("OK", role: .cancel) {}
        } message: { Text(errorText) }
    }

    private var projectsScreen: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 21) {
                header
                HStack {
                    Text("Projects").font(.system(size: 29, weight: .bold))
                    Spacer()
                    Text("\(workspace.projects.count) PROJECT\(workspace.projects.count == 1 ? "" : "S")")
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .tracking(1).foregroundStyle(ForgePalette.muted)
                        .padding(.horizontal, 10).padding(.vertical, 7)
                        .background(ForgePalette.surface, in: Capsule())
                }
                if workspace.projects.isEmpty {
                    emptyState("No projects", detail: "Create a project. It will be saved on this iPhone.", icon: "folder.badge.plus")
                }
                ForEach(workspace.projects) { project in projectCard(project) }
                Button {
                    newName = ""
                    showingNewProject = true
                } label: {
                    Label("New project", systemImage: "plus")
                        .font(.system(size: 15, weight: .medium))
                        .frame(maxWidth: .infinity).padding(.vertical, 15)
                        .background(ForgePalette.surface, in: RoundedRectangle(cornerRadius: 15))
                        .overlay(RoundedRectangle(cornerRadius: 15).stroke(Color.white.opacity(0.07)))
                }.buttonStyle(.plain)
                VStack(alignment: .leading, spacing: 9) {
                    sectionLabel("LOCAL WORKSPACE")
                    Label("Saved in On My iPhone · IPA-forge", systemImage: "internaldrive")
                        .font(.system(size: 12)).foregroundStyle(ForgePalette.muted)
                    Label("Files remain after closing the app", systemImage: "checkmark.circle")
                        .font(.system(size: 12)).foregroundStyle(ForgePalette.muted)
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
            }.padding(.horizontal, 10).padding(.vertical, 7).background(ForgePalette.surface, in: Capsule())
        }
    }

    private func projectCard(_ project: ForgeProject) -> some View {
        let nodes = workspace.nodes(in: project)
        return VStack(alignment: .leading, spacing: 12) {
            Button {
                selectedProjectID = project.id
                selectedPath = nodes.first(where: { !$0.isDirectory })?.path
                selectedTab = .editor
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "folder.fill").font(.system(size: 23)).foregroundStyle(ForgePalette.accent)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(project.name).font(.system(size: 16, weight: .semibold)).foregroundStyle(.white)
                        Text("\(nodes.filter { !$0.isDirectory }.count) files · Swift project")
                            .font(.system(size: 12)).foregroundStyle(ForgePalette.muted)
                    }
                    Spacer()
                    Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(ForgePalette.muted)
                }
            }.buttonStyle(.plain)
            Rectangle().fill(Color.white.opacity(0.07)).frame(height: 1)
            ForEach(nodes.prefix(5)) { node in
                Button {
                    selectedProjectID = project.id
                    selectedPath = node.isDirectory ? nil : node.path
                    selectedTab = .editor
                } label: {
                    HStack(spacing: 9) {
                        Image(systemName: node.isDirectory ? "folder" : fileIcon(node.name))
                            .foregroundStyle(node.isDirectory ? ForgePalette.accent : Color(red: 0.80, green: 0.68, blue: 0.48))
                        Text(node.path).font(.system(size: 12)).foregroundStyle(Color.white.opacity(0.82)).lineLimit(1)
                        Spacer()
                    }.padding(.vertical, 2)
                }.buttonStyle(.plain)
            }
            HStack {
                Button {
                    selectedProjectID = project.id
                    newName = ""
                    newItemParent = ""
                    createDirectory = false
                    showingNewItem = true
                } label: {
                    Label("New file", systemImage: "plus").font(.system(size: 12, weight: .medium)).foregroundStyle(ForgePalette.muted)
                }.buttonStyle(.plain)
                Spacer()
                Button {
                    selectedProjectID = project.id
                    showingFileImporter = true
                } label: {
                    Label("Import", systemImage: "square.and.arrow.down").font(.system(size: 12, weight: .medium)).foregroundStyle(ForgePalette.muted)
                }.buttonStyle(.plain)
            }.padding(.top, 3)
        }
        .padding(16).background(ForgePalette.surface, in: RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.white.opacity(0.055)))
    }

    private var editorScreen: some View {
        VStack(spacing: 0) {
            screenHeader("Editor", subtitle: selectedProject?.name ?? "No project selected")
            if selectedProject != nil {
                HStack(spacing: 8) {
                    Button { newName = ""; newItemParent = ""; createDirectory = false; showingNewItem = true } label: {
                        Label("File", systemImage: "doc.badge.plus")
                    }
                    Button { newName = ""; newItemParent = ""; createDirectory = true; showingNewItem = true } label: {
                        Label("Folder", systemImage: "folder.badge.plus")
                    }
                    Button { showingFileImporter = true } label: {
                        Label("Import", systemImage: "square.and.arrow.down")
                    }
                    Spacer()
                }
                .font(.system(size: 11, weight: .medium)).foregroundStyle(ForgePalette.muted)
                .padding(.horizontal, 18).padding(.vertical, 10)
                ScrollView {
                    LazyVStack(spacing: 2) {
                        ForEach(projectNodes) { node in
                            HStack(spacing: 10) {
                                Image(systemName: node.isDirectory ? "folder.fill" : fileIcon(node.name))
                                    .foregroundStyle(node.isDirectory ? ForgePalette.accent : Color(red: 0.80, green: 0.68, blue: 0.48))
                                Button {
                                    if node.isDirectory {
                                        newItemParent = node.path
                                    } else {
                                        selectedPath = node.path
                                    }
                                } label: {
                                    Text(node.path).font(.system(size: 12, design: .monospaced))
                                        .foregroundStyle(selectedPath == node.path ? .white : ForgePalette.muted)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                }.buttonStyle(.plain)
                                Menu {
                                    Button { rename(node, in: selectedProject!) } label: { Label("Rename", systemImage: "pencil") }
                                    Button(role: .destructive) {
                                        do {
                                            try workspace.delete(node, in: selectedProject!)
                                            if selectedPath == node.path { selectedPath = nil }
                                        } catch { presentError(error) }
                                    } label: { Label("Delete", systemImage: "trash") }
                                } label: {
                                    Image(systemName: "ellipsis").foregroundStyle(ForgePalette.muted).padding(5)
                                }
                            }.padding(.horizontal, 18).padding(.vertical, 8)
                        }
                    }
                }
                Rectangle().fill(Color.white.opacity(0.07)).frame(height: 1)
                if let project = selectedProject, let node = selectedNode {
                    HStack {
                        Text(node.path).font(.system(size: 11, weight: .medium, design: .monospaced)).foregroundStyle(ForgePalette.muted)
                        Spacer()
                        Text("SAVED LOCALLY").font(.system(size: 9, weight: .semibold, design: .monospaced)).foregroundStyle(ForgePalette.muted)
                    }.padding(.horizontal, 18).padding(.vertical, 9)
                    TextEditor(text: Binding(
                        get: { workspace.read(node, in: project) },
                        set: { workspace.write($0, to: node, in: project) }
                    ))
                    .font(.system(size: 13, weight: .regular, design: .monospaced))
                    .scrollContentBackground(.hidden)
                    .foregroundStyle(Color(red: 0.80, green: 0.82, blue: 0.87))
                    .padding(10).background(ForgePalette.background)
                } else {
                    emptyState("Select a file", detail: "Choose a file from the project tree to edit it.", icon: "doc.text")
                }
            } else {
                emptyState("No project", detail: "Create a project first.", icon: "folder.badge.plus")
            }
        }
    }

    private var buildScreen: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 19) {
                screenHeader("Build", subtitle: "Local IPA packager")
                VStack(alignment: .leading, spacing: 13) {
                    sectionLabel("INPUT APPLICATION")
                    HStack(spacing: 11) {
                        Image(systemName: "app.dashed").font(.system(size: 24)).foregroundStyle(ForgePalette.accent)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(importedAppURL?.lastPathComponent ?? "No .app selected")
                                .font(.system(size: 14, weight: .semibold)).lineLimit(1)
                            Text(importedAppURL == nil ? "Select a compiled app bundle" : "Ready to package")
                                .font(.system(size: 11)).foregroundStyle(ForgePalette.muted)
                        }
                        Spacer()
                    }
                    Button { showingAppImporter = true } label: {
                        Label("Choose .app from Files", systemImage: "folder")
                            .font(.system(size: 13, weight: .medium))
                            .frame(maxWidth: .infinity).padding(.vertical, 12)
                            .background(ForgePalette.raised, in: RoundedRectangle(cornerRadius: 11))
                    }.buttonStyle(.plain)
                    Button(action: packageIPA) {
                        HStack {
                            if isBuilding { ProgressView().tint(.black) }
                            Label(isBuilding ? "Packaging…" : "Build IPA", systemImage: "hammer.fill")
                        }
                        .font(.system(size: 14, weight: .semibold)).foregroundStyle(.black)
                        .frame(maxWidth: .infinity).padding(.vertical, 14)
                        .background(importedAppURL == nil || isBuilding ? ForgePalette.muted : .white, in: RoundedRectangle(cornerRadius: 11))
                    }.buttonStyle(.plain).disabled(importedAppURL == nil || isBuilding)
                    if let outputURL {
                        ShareLink(item: outputURL) {
                            Label("Save / Share IPA", systemImage: "square.and.arrow.up")
                                .font(.system(size: 13, weight: .medium))
                                .frame(maxWidth: .infinity).padding(.vertical, 12)
                                .background(ForgePalette.raised, in: RoundedRectangle(cornerRadius: 11))
                        }
                    }
                }
                .padding(16).background(ForgePalette.surface, in: RoundedRectangle(cornerRadius: 18))
                VStack(alignment: .leading, spacing: 9) {
                    sectionLabel("BUILD LOG")
                    VStack(alignment: .leading, spacing: 7) {
                        ForEach(Array(buildLog.enumerated()), id: \.offset) { _, line in
                            Text(line).font(.system(size: 11, design: .monospaced))
                                .foregroundStyle(ForgePalette.muted).frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }.padding(14).background(Color.black.opacity(0.28), in: RoundedRectangle(cornerRadius: 12))
                }
                VStack(alignment: .leading, spacing: 6) {
                    Text("Builder scope").font(.system(size: 13, weight: .semibold))
                    Text("Packages an already compiled .app into Payload/*.app IPA locally. It does not compile Swift source or sign the app.")
                        .font(.system(size: 11)).foregroundStyle(ForgePalette.muted)
                }
            }.padding(.horizontal, 20).padding(.top, 16).padding(.bottom, 28)
        }
    }

    private var settingsScreen: some View {
        VStack(alignment: .leading, spacing: 20) {
            screenHeader("Settings", subtitle: "IPA-forge preferences")
            VStack(spacing: 0) {
                settingsRow("Workspace", value: "On device", icon: "internaldrive")
                Divider().overlay(Color.white.opacity(0.06))
                settingsRow("Build mode", value: "IPA packaging", icon: "hammer")
                Divider().overlay(Color.white.opacity(0.06))
                settingsRow("Appearance", value: "Dark", icon: "moon")
                Divider().overlay(Color.white.opacity(0.06))
                settingsRow("Version", value: "0.2 Preview", icon: "info.circle")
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
        .padding(.top, 11).padding(.bottom, 7).background(.ultraThinMaterial)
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
            Text(title).font(.system(size: 29, weight: .bold))
            Text(subtitle).font(.system(size: 12)).foregroundStyle(ForgePalette.muted)
        }.frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 20).padding(.top, 16).padding(.bottom, 12)
    }

    private func sectionLabel(_ value: String) -> some View {
        Text(value).font(.system(size: 10, weight: .semibold, design: .monospaced))
            .tracking(1).foregroundStyle(ForgePalette.muted)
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
            Text(detail).font(.system(size: 12)).foregroundStyle(ForgePalette.muted).multilineTextAlignment(.center)
        }.frame(maxWidth: .infinity, maxHeight: .infinity).padding(24)
    }

    private var newProjectSheet: some View {
        NavigationStack {
            Form {
                Section("Project name") {
                    TextField("MyApp", text: $newName).textInputAutocapitalization(.never)
                }
            }
            .navigationTitle("New project").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { showingNewProject = false } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(action: {
                        do {
                            let project = try workspace.createProject(named: newName)
                            selectedProjectID = project.id
                            selectedPath = "Sources/ContentView.swift"
                            showingNewProject = false
                        } catch { presentError(error) }
                    }) { Text("Create") }
                    .disabled(newName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }.presentationDetents([.medium])
    }

    private var newItemSheet: some View {
        NavigationStack {
            Form {
                Section(createDirectory ? "Folder name" : "File name") {
                    TextField(createDirectory ? "Resources" : "NewFile.swift", text: $newName)
                        .textInputAutocapitalization(.never).autocorrectionDisabled()
                }
                if !newItemParent.isEmpty {
                    Section("Parent folder") { Text(newItemParent).foregroundStyle(.secondary) }
                }
            }
            .navigationTitle(createDirectory ? "New folder" : "New file").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { showingNewItem = false } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(action: {
                        guard let project = selectedProject else { return }
                        do {
                            let node = try workspace.createItem(in: project, named: newName, parent: newItemParent, directory: createDirectory)
                            selectedPath = node.isDirectory ? nil : node.path
                            showingNewItem = false
                        } catch { presentError(error) }
                    }) { Text("Create") }
                    .disabled(newName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }.presentationDetents([.medium])
    }

    private func rename(_ node: ForgeNode, in project: ForgeProject) {
        let alert = UIAlertController(title: "Rename", message: node.path, preferredStyle: .alert)
        alert.addTextField { $0.text = node.name }
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Save", style: .default) { _ in
            do {
                try workspace.rename(node, to: alert.textFields?.first?.text ?? "", in: project)
                selectedPath = nil
            } catch { presentError(error) }
        })
        UIApplication.shared.forgeTopController?.present(alert, animated: true)
    }

    private func packageIPA() {
        guard let appURL = importedAppURL, !isBuilding else { return }
        isBuilding = true
        outputURL = nil
        addBuildLog("Начата локальная упаковка .app…")
        Task {
            do {
                let result = try await Task.detached(priority: .userInitiated) {
                    try ForgeWorkspace.packageIPAFile(from: appURL)
                }.value
                outputURL = result
                addBuildLog("Готово: \(result.lastPathComponent)")
                addBuildLog("IPA сохранён в IPA-forge/Builds.")
            } catch {
                addBuildLog("Ошибка: \(error.localizedDescription)")
                presentError(error)
            }
            isBuilding = false
        }
    }

    private func addBuildLog(_ line: String) {
        buildLog.insert(line, at: 0)
        if buildLog.count > 30 { buildLog.removeLast() }
    }

    private func presentError(_ error: Error) {
        errorText = error.localizedDescription
        showError = true
    }

    private func fileIcon(_ name: String) -> String {
        if name.hasSuffix(".swift") { return "chevron.left.forwardslash.chevron.right" }
        if name.hasSuffix(".plist") || name.hasSuffix(".json") { return "curlybraces" }
        if name.hasSuffix(".png") || name.hasSuffix(".jpg") { return "photo" }
        return "doc.text"
    }
}

private enum ForgeTab { case projects, editor, build, settings }

private extension UIApplication {
    var forgeTopController: UIViewController? {
        connectedScenes.compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows).first(where: \.isKeyWindow)?
            .rootViewController?.forgeTopController
    }
}

private extension UIViewController {
    var forgeTopController: UIViewController? {
        if let presentedViewController { return presentedViewController.forgeTopController }
        if let navigation = self as? UINavigationController { return navigation.visibleViewController?.forgeTopController }
        if let tabs = self as? UITabBarController { return tabs.selectedViewController?.forgeTopController }
        return self
    }
}
