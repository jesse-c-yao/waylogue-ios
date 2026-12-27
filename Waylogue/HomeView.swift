import SwiftUI

enum HomeMode: String, CaseIterable, Identifiable {
    case earth
    case journey

    var id: String { rawValue }
}

struct HomeView: View {
    private let copy = AppCopyProvider.current.waylogue

    @EnvironmentObject private var model: AppModel
    @State private var mode: HomeMode = .earth
    @State private var isShowingProfile = false
    @State private var isCreatingJourney = false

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
                        EarthView()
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
                        isCreatingJourney = true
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
            .fullScreenCover(isPresented: $isCreatingJourney) {
                JourneyEditorView()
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
    @State private var choosingCity = false
    @State private var choosingCountry = false
    @State private var saveFailed = false
    private let zh = AppCopyProvider.currentLanguageCode == "zh"

    init(profile: LocalProfile) {
        _draft = State(initialValue: profile)

    }

    var body: some View {
        NavigationStack {
            Form {
                Section(zh ? "显示名称（选填）" : "Display name (optional)") {
                    TextField(zh ? "显示名称" : "Display name", text: Binding(
                        get: { draft.displayName ?? "" }, set: { draft.displayName = $0 }
                    ))
                    .textContentType(.nickname)
                }
                Section {
                    Button {
                        choosingCountry = true
                    } label: {
                        LabeledContent(zh ? "本国" : "Home country", value: draft.homeCountry.localized.name)
                    }
                    Button {
                        choosingCity = true
                    } label: {
                        LabeledContent(zh ? "家乡城市（选填）" : "Home city (optional)",
                                       value: draft.homeCity?.displayName ?? (zh ? "未设置" : "Not set"))
                    }
                    .disabled(GlobalAtlas.cities(in: draft.homeCountry.alpha2).isEmpty)
                    if draft.homeCityID != nil {
                        Button(zh ? "清除家乡城市" : "Clear home city") { draft.homeCityID = nil }
                    }
                }
                Section(zh ? "个人 ID" : "Profile ID") {
                    Text(draft.id.uuidString).font(.caption.monospaced()).textSelection(.enabled)
                }
                Section(zh ? "成员" : "Members") {
                    ForEach(draft.members) { member in
                        Button { selectedMember = member } label: {
                            LabeledContent(member.name, value: member.relationship ?? (zh ? "关系未设置" : "Relationship not set"))
                        }
                    }
                    Button { selectedMember = LocalMember(name: "") } label: {
                        Label(zh ? "添加成员" : "Add member", systemImage: "person.badge.plus")
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(AppTheme.background.ignoresSafeArea())
            .navigationTitle(zh ? "个人资料" : "Profile")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(zh ? "取消" : "Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(zh ? "保存" : "Save") {
                        let name = draft.displayName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                        draft.displayName = name.isEmpty ? nil : name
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
                MemberEditor(member: member) { updated in
                    if let index = draft.members.firstIndex(where: { $0.id == updated.id }) {
                        draft.members[index] = updated
                    } else { draft.members.append(updated) }
                    selectedMember = nil
                }
            }
            .sheet(isPresented: $choosingCity) {
                CityPicker(country: draft.homeCountry.alpha2, allowsCustomEntry: false) { city, _ in
                    draft.homeCityID = city?.id
                    choosingCity = false
                }
            }
            .sheet(isPresented: $choosingCountry) {
                LocationPickerView(maxZoom: 11) { draft.homeCountry = $0 }
            }
            .alert(zh ? "无法保存资料" : "Unable to save profile", isPresented: $saveFailed) {
                Button(zh ? "好" : "OK", role: .cancel) {}
            }
        }
    }
}

private struct MemberEditor: View {
    @Environment(\.dismiss) private var dismiss
    @State private var member: LocalMember
    let onSave: (LocalMember) -> Void
    private let zh = AppCopyProvider.currentLanguageCode == "zh"

    init(member: LocalMember, onSave: @escaping (LocalMember) -> Void) {
        _member = State(initialValue: member)
        self.onSave = onSave
    }
    var body: some View {
        NavigationStack {
            Form {
                TextField(zh ? "姓名" : "Name", text: $member.name)
                TextField(zh ? "与我的关系" : "Relationship to me", text: Binding(
                    get: { member.relationship ?? "" }, set: { member.relationship = $0 }))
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
                        member.relationship = member.relationship?.trimmingCharacters(in: .whitespacesAndNewlines)
                        onSave(member)
                    }.disabled(member.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                               (member.relationship ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }.preferredColorScheme(.dark).tint(AppTheme.accent)
    }
}
