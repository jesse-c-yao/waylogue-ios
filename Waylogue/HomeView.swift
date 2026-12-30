import SwiftUI

enum HomeMode: String, CaseIterable, Identifiable {
    case earth
    case journey

    var id: String { rawValue }
}

private struct JourneyEditorPresentation: Identifiable {
    let id = UUID()
    let initialCountry: MapCountry?
}

struct HomeView: View {
    private let copy = AppCopyProvider.current.waylogue

    @EnvironmentObject private var model: AppModel
    @State private var mode: HomeMode = .earth
    @State private var isShowingProfile = false
    @State private var selectedCountry: MapCountry?
    @State private var editorPresentation: JourneyEditorPresentation?

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                HomeModeSwitch(mode: $mode, earth: copy.home.earth, journey: copy.home.journey)
                    .frame(maxWidth: .infinity)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal)
                    .padding(.bottom, 12)

                Group {
                    switch mode {
                    case .earth:
                        EarthView(selectedCountry: $selectedCountry)
                    case .journey:
                        JourneyListView()
                    }
                }
            }
            .background(AppTheme.background.ignoresSafeArea())
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(action: showProfile) {
                        profileLabel
                    }
                }

                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        editorPresentation = JourneyEditorPresentation(initialCountry: selectedCountry)
                    } label: {
                        Image(systemName: "plus")
                            .fontWeight(.semibold)
                    }
                    .accessibilityLabel("Create journey")
                }
            }
            .sheet(isPresented: $isShowingProfile) {
                ProfileView(profile: model.profile)
            }
            .fullScreenCover(item: $editorPresentation) { presentation in
                JourneyEditorView(initialCountry: presentation.initialCountry)
            }
            .alert(
                "Unable to load journeys",
                isPresented: Binding(
                    get: { model.errorMessage != nil },
                    set: { if !$0 { model.errorMessage = nil } }
                )
            ) {
                Button("OK", role: .cancel) {
                    model.errorMessage = nil
                }
            } message: {
                Text(model.errorMessage ?? "")
            }
        }
        .tint(AppTheme.accent)
    }

    private var profileLabel: some View {
        let name = model.profile.displayName ?? ""
        let fallback = AppCopyProvider.currentLanguageCode == "zh" ? "个人资料" : "Profile"
        let initials = name.split(whereSeparator: { $0.isWhitespace }).prefix(2).compactMap { $0.first }
        return HStack(spacing: 7) {
            ZStack {
                Circle().fill(AppTheme.accent.opacity(0.18))
                if initials.isEmpty {
                    Image(systemName: "person.fill").font(.caption)
                } else {
                    Text(String(initials).uppercased()).font(.caption.bold()).minimumScaleFactor(0.65)
                }
            }
            .frame(width: 28, height: 28)
            .foregroundStyle(AppTheme.accent)
            .accessibilityHidden(true)
            Text(name.isEmpty ? fallback : name)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(AppTheme.primaryText)
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(maxWidth: 142, alignment: .leading)
                .fixedSize(horizontal: true, vertical: false)
        }
        .accessibilityLabel(name.isEmpty ? fallback : fallback + ", " + name)
    }

    private func showProfile() {
        isShowingProfile = true
    }
}

// Keep the two title colors local to this control, independent of the system theme.
private struct HomeModeSwitch: UIViewRepresentable {
    @Binding var mode: HomeMode
    let earth: String
    let journey: String

    func makeUIView(context: Context) -> UISegmentedControl {
        let control = UISegmentedControl(items: [earth, journey])
        control.backgroundColor = UIColor(AppTheme.surface)
        control.selectedSegmentTintColor = .white
        control.setTitleTextAttributes([.foregroundColor: UIColor(AppTheme.primaryText)], for: .normal)
        control.setTitleTextAttributes([.foregroundColor: UIColor(AppTheme.background)], for: .selected)
        control.addAction(UIAction { action in
            guard let sender = action.sender as? UISegmentedControl else { return }
            mode = sender.selectedSegmentIndex == 0 ? .earth : .journey
        }, for: .valueChanged)
        return control
    }

    func updateUIView(_ control: UISegmentedControl, context: Context) {
        control.selectedSegmentIndex = mode == .earth ? 0 : 1
    }
}

private struct ProfileView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var draft: LocalProfile
    @State private var selectedMember: LocalMember?
    @State private var choosingHome = false
    @State private var showingNewGroup = false
    @State private var saveFailed = false
    private let zh = AppCopyProvider.currentLanguageCode == "zh"

    init(profile: LocalProfile) {
        _draft = State(initialValue: profile)

    }

    var body: some View {
        NavigationStack {
            Form {
                Section(zh ? "昵称" : "Nickname") {
                    TextField(zh ? "昵称" : "Nickname", text: Binding(
                        get: { draft.displayName ?? "" }, set: { draft.displayName = $0 }
                    ))
                    .textContentType(.nickname)
                }
                Section(zh ? "姓名（选填）" : "Full name (optional)") {
                    TextField(zh ? "姓名" : "Full name", text: Binding(
                        get: { draft.name ?? "" }, set: { draft.name = $0 }
                    ))
                    .textContentType(.name)
                }
                Section(zh ? "我的家" : "Home") {
                    Button { choosingHome = true } label: {
                        LabeledContent(zh ? "我的家" : "Home", value: homeSummary)
                    }
                }
                Section(zh ? "个人 ID" : "Profile ID") {
                    Text(draft.id.uuidString).font(.caption.monospaced()).textSelection(.enabled)
                }
                Section(zh ? "成员" : "Members") {
                    ForEach(memberGroups) { group in
                        DisclosureGroup {
                            ForEach(members(in: group)) { member in
                                Button { selectedMember = member } label: {
                                    LabeledContent(member.name, value: MemberRelationship.displayName(for: member.relationship))
                                }
                            }
                            Button {
                                selectedMember = LocalMember(name: "", relationship: group.key)
                            } label: {
                                Label(zh ? "添加成员" : "Add member", systemImage: "person.badge.plus")
                            }
                        } label: {
                            LabeledContent(group.displayName, value: String(members(in: group).count))
                        }
                    }
                    Button { showingNewGroup = true } label: {
                        Label(zh ? "添加成员组" : "Add member group", systemImage: "folder.badge.plus")
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(AppTheme.background.ignoresSafeArea())
            .navigationTitle(zh ? "关于我" : "About me")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(zh ? "取消" : "Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(zh ? "保存" : "Save") {
                        let nickname = draft.displayName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                        draft.displayName = nickname.isEmpty ? nil : nickname
                        let fullName = draft.name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                        draft.name = fullName.isEmpty ? nil : fullName
                        draft.familyMembers = draft.members.map(\.name)
                        do {
                            try model.saveProfile(draft)
                            dismiss()
                        } catch {
                            saveFailed = true
                        }
                    }
                }
            }
            .preferredColorScheme(.dark)
            .tint(AppTheme.accent)
            .sheet(item: $selectedMember) { member in
                MemberEditor(member: member, customGroups: draft.memberGroups) { updated in
                    if let index = draft.members.firstIndex(where: { $0.id == updated.id }) {
                        draft.members[index] = updated
                    } else { draft.members.append(updated) }
                    selectedMember = nil
                }
            }
            .sheet(isPresented: $choosingHome) {
                HomeLocationPicker(profile: draft) { country, provinceCode, city in
                    draft.homeCountry = country
                    draft.homeProvinceCode = provinceCode
                    draft.homeCityID = city?.id
                    choosingHome = false
                }
            }
            .sheet(isPresented: $showingNewGroup) {
                MemberGroupEditor { name in
                    addMemberGroup(name)
                }
            }
            .alert(zh ? "无法保存资料" : "Unable to save profile", isPresented: $saveFailed) {
                Button(zh ? "好" : "OK", role: .cancel) {}
            }
        }
    }

    private var memberGroups: [MemberGroup] {
        let builtIn = MemberRelationship.allCases.map {
            MemberGroup(key: $0.rawValue, displayName: $0.displayName)
        }
        let custom = draft.memberGroups.map { MemberGroup(key: $0, displayName: $0) }
        return builtIn + custom
    }

    private func members(in group: MemberGroup) -> [LocalMember] {
        draft.members.filter {
            ($0.relationship ?? MemberRelationship.family.rawValue) == group.key
        }
    }

    private func addMemberGroup(_ name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty,
           !draft.memberGroups.contains(trimmed),
           !MemberRelationship.allCases.contains(where: { $0.rawValue == trimmed }) {
            draft.memberGroups.append(trimmed)
        }
        showingNewGroup = false
    }

    private var homeSummary: String {
        var parts = [draft.homeCountry.localized.name]
        if let province = draft.homeProvince {
            let name = province.displayName
            if parts.last != name { parts.append(name) }
        }
        if let city = draft.homeCity {
            let name = city.displayName
            if parts.last != name { parts.append(name) }
        } else {
            parts.append(zh ? "选择城市" : "Select city")
        }
        return parts.joined(separator: " · ")
    }
}

private enum HomePickStep: Hashable {
    case provinces(String)
    case cities(String, String?)
}

private struct HomeLocationPicker: View {
    @Environment(\.dismiss) private var dismiss
    private let zh = AppCopyProvider.currentLanguageCode == "zh"

    @State private var country: MapCountry
    @State private var path = NavigationPath()
    @State private var search = ""

    let onComplete: (MapCountry, String?, AtlasCity?) -> Void

    init(profile: LocalProfile, onComplete: @escaping (MapCountry, String?, AtlasCity?) -> Void) {
        _country = State(initialValue: profile.homeCountry)
        self.onComplete = onComplete
    }

    var body: some View {
        NavigationStack(path: $path) {
            List {
                ForEach(filteredCountries) { picked in
                    Button {
                        country = picked
                        let provinces = GlobalAtlas.provinces(in: picked.alpha2)
                        path.append(provinces.isEmpty
                            ? HomePickStep.cities(picked.alpha2, nil)
                            : HomePickStep.provinces(picked.alpha2))
                    } label: {
                        HStack {
                            Text(picked.name)
                            Spacer()
                            if picked.id == country.id {
                                Image(systemName: "checkmark").foregroundStyle(AppTheme.accent)
                            }
                        }
                    }
                }
            }
            .searchable(text: $search)
            .navigationTitle(zh ? "选择国家" : "Choose country")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(zh ? "取消" : "Cancel") { dismiss() }
                }
            }
            .navigationDestination(for: HomePickStep.self) { step in
                switch step {
                case let .provinces(alpha2):
                    provinceList(alpha2)
                case let .cities(alpha2, provinceCode):
                    cityList(alpha2, provinceCode)
                }
            }
        }
    }

    private var filteredCountries: [MapCountry] {
        let query = GlobalAtlas.normalized(search)
        return CountryCodes.all.filter {
            query.isEmpty || GlobalAtlas.normalized($0.name).contains(query)
        }
    }

    private func provinceList(_ alpha2: String) -> some View {
        let provinces = GlobalAtlas.provinces(in: alpha2)
        let unassigned = GlobalAtlas.cities(in: alpha2, province: nil)
        return List {
            ForEach(provinces, id: \.code) { province in
                Button(province.displayName) {
                    path.append(HomePickStep.cities(alpha2, province.code))
                }
            }
            if !unassigned.isEmpty {
                Button(zh ? "其他" : "Other") {
                    path.append(HomePickStep.cities(alpha2, nil))
                }
            }
        }
        .navigationTitle(zh ? "选择省份" : "Choose province")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func cityList(_ alpha2: String, _ provinceCode: String?) -> some View {
        let cities = GlobalAtlas.cities(in: alpha2, province: provinceCode)
            .sorted { $0.rank == $1.rank ? $0.name < $1.name : $0.rank > $1.rank }
        return Group {
            if cities.isEmpty {
                ContentUnavailableView(
                    zh ? "此地区暂无城市" : "No cities available",
                    systemImage: "building.2"
                )
            } else {
                List(cities) { city in
                    Button(city.displayName) {
                        onComplete(country, provinceCode, city)
                        dismiss()
                    }
                }
            }
        }
        .navigationTitle(zh ? "选择城市" : "Choose city")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct MemberEditor: View {
    @Environment(\.dismiss) private var dismiss
    @State private var member: LocalMember
    let onSave: (LocalMember) -> Void
    let customGroups: [String]
    private let zh = AppCopyProvider.currentLanguageCode == "zh"

    init(member: LocalMember, customGroups: [String] = [], onSave: @escaping (LocalMember) -> Void) {
        _member = State(initialValue: member)
        self.customGroups = customGroups
        self.onSave = onSave
    }

    private var relationships: [(key: String, name: String)] {
        let builtIn = MemberRelationship.allCases.map { (key: $0.rawValue, name: $0.displayName) }
        let custom = customGroups.map { (key: $0, name: $0) }
        return builtIn + custom
    }

    var body: some View {
        NavigationStack {
            Form {
                TextField(zh ? "姓名" : "Name", text: $member.name)
                Picker(zh ? "与我的关系" : "Relationship", selection: Binding(
                    get: { member.relationship ?? MemberRelationship.family.rawValue },
                    set: { member.relationship = $0 }
                )) {
                    ForEach(relationships, id: \.key) { relationship in
                        Text(relationship.name).tag(relationship.key)
                    }
                }
                LabeledContent("ID", value: member.id.uuidString).font(.caption.monospaced())
            }
            .scrollContentBackground(.hidden)
            .background(AppTheme.background.ignoresSafeArea())
            .navigationTitle(zh ? "成员" : "Member")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(zh ? "取消" : "Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(zh ? "保存" : "Save") {
                        member.name = member.name.trimmingCharacters(in: .whitespacesAndNewlines)
                        if member.relationship == nil || member.relationship?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == true {
                            member.relationship = MemberRelationship.family.rawValue
                        }
                        onSave(member)
                    }.disabled(member.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
        .preferredColorScheme(.dark)
        .tint(AppTheme.accent)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}

private struct MemberGroup: Identifiable {
    let key: String
    let displayName: String
    var id: String { key }
}

private struct MemberGroupEditor: View {
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    let onSave: (String) -> Void
    private let zh = AppCopyProvider.currentLanguageCode == "zh"

    var body: some View {
        NavigationStack {
            Form {
                TextField(zh ? "组名" : "Group name", text: $name)
            }
            .scrollContentBackground(.hidden)
            .background(AppTheme.background.ignoresSafeArea())
            .navigationTitle(zh ? "添加成员组" : "Add member group")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(zh ? "取消" : "Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(zh ? "保存" : "Save") {
                        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !trimmed.isEmpty else { return }
                        onSave(trimmed)
                    }
                }
            }
        }
        .preferredColorScheme(.dark)
        .tint(AppTheme.accent)
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
    }
}
