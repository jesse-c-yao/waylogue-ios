import SwiftUI
import WaylogueData

struct JourneyEditorView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var model: AppModel
    @State private var draft: Journey
    @State private var companion = ""
    @State private var choosingCountry = false
    @State private var choosingCity = false
    @State private var editing: Bool
    @State private var isSaving = false
    @State private var showNextStep = false
    @State private var saveError: String?
    private let zh = AppCopyProvider.currentLanguageCode == "zh"

    init(journey: Journey? = nil) {
        _editing = State(initialValue: journey != nil)
        _draft = State(initialValue: journey ?? Journey(destination: ""))
    }

    var body: some View {
        NavigationStack {
            Form {
                location
                Section(zh ? "标题" : "Title") {
                    TextField(zh ? "自动生成" : "Automatic title", text: Binding(
                        get: { draft.title }, set: { draft.title = $0 }
                    ), axis: .vertical)
                    if draft.customTitle != nil {
                        Button(zh ? "恢复自动标题" : "Use automatic title") { draft.customTitle = nil }
                    }
                }
                Section(zh ? "日期（选填）" : "Dates (optional)") {
                    dayPicker(zh ? "开始" : "From", day: $draft.startDate, suggestion: draft.endDate)
                    dayPicker(zh ? "结束" : "To", day: $draft.endDate, suggestion: draft.startDate)
                    if let duration = draft.durationLabel {
                        LabeledContent(zh ? "时长" : "Duration", value: duration)
                    }
                    if !draft.hasValidDates {
                        Text(zh ? "结束日期不能早于开始日期。" : "End date must be on or after the start date.")
                            .foregroundStyle(.red)
                    }
                }
                people
                Section(zh ? "备注" : "Notes") {
                    TextField(zh ? "简短记录" : "A short memory", text: $draft.notes, axis: .vertical)
                        .lineLimit(2...5)
                }
                if editing {
                    Section(zh ? "文章" : "Article") {
                        TextEditor(text: Binding(
                            get: { draft.article ?? "" }, set: { draft.article = $0.isEmpty ? nil : $0 }
                        ))
                        .scrollContentBackground(.hidden)
                        .frame(minHeight: 160)
                    }
                    Section {
                        LabeledContent(zh ? "照片" : "Photos", value: String(draft.photoIDs?.count ?? 0))
                        LabeledContent(zh ? "视频" : "Videos", value: String(draft.videoIDs?.count ?? 0))
                    } header: {
                        Text(zh ? "媒体关联" : "Media links")
                    } footer: {
                        Text(zh ? "照片和视频关联功能尚未开放。" : "Photo and video linking isn’t available yet.")
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(AppTheme.background.ignoresSafeArea())
            .disabled(isSaving)
            .navigationTitle(editing ? (zh ? "编辑旅程" : "Edit Journey") : (zh ? "新建旅程" : "New Journey"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(zh ? "取消" : "Cancel") { dismiss() }.disabled(isSaving)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(editing ? (zh ? "保存" : "Save") : (zh ? "创建" : "Create")) { save() }
                        .disabled(isSaving || showNextStep || !draft.hasLocation || !draft.hasValidDates)
                }
            }
            .alert(zh ? "旅程已保存" : "Journey saved", isPresented: $showNextStep) {
                Button(zh ? "继续" : "Continue") { continueEditing() }
                Button(zh ? "稍后再说" : "Maybe Later", role: .cancel) { dismiss() }
            } message: {
                Text(zh ? "现在写一篇文章或查看媒体关联？照片和视频关联功能尚未开放。" :
                        "Add an article or review media links now? Photo and video linking isn’t available yet.")
            }
            .alert(zh ? "保存失败" : "Couldn’t save journey", isPresented: Binding(
                get: { saveError != nil }, set: { if !$0 { saveError = nil } }
            )) {
                Button(zh ? "好" : "OK", role: .cancel) {}
            } message: {
                Text(saveError ?? "")
            }
            .sheet(isPresented: $choosingCountry) {
                LocationPickerView(maxZoom: 9) { country in
                    if draft.countryCode != country.id {
                        draft.destination = ""
                        draft.cityCode = nil
                    }
                    draft.countryCode = country.id
                    draft.countryCodeAlpha2 = country.alpha2
                    if country.alpha2 == "SG", draft.destination.isEmpty {
                        let city = GlobalAtlas.city(named: "Singapore", in: "SG")
                        draft.destination = city?.displayName ?? country.name
                        draft.cityCode = city?.id
                    }
                }
            }
            .sheet(isPresented: $choosingCity) {
                CityPicker(country: draft.countryCodeAlpha2 ?? "") { city, name in
                    draft.cityCode = city?.id
                    draft.destination = name
                    choosingCity = false
                }
            }
        }
        .preferredColorScheme(.dark)
        .tint(AppTheme.accent)
    }

    private var location: some View {
        Section(zh ? "地点" : "Location") {
            Button { choosingCountry = true } label: {
                LabeledContent(zh ? "国家或地区" : "Country or region",
                               value: draft.countryName ?? (zh ? "选择" : "Select"))
            }
            if draft.countryCodeAlpha2 != "SG" || draft.destination.isEmpty {
                Button { choosingCity = true } label: {
                    LabeledContent(zh ? "城市" : "City",
                                   value: draft.destination.isEmpty ? (zh ? "选择" : "Select") : draft.destination)
                }
                .disabled(draft.countryCode == nil)
            }
        }
    }

    @ViewBuilder
    private func dayPicker(_ label: String, day: Binding<JourneyDay?>, suggestion: JourneyDay?) -> some View {
        if let selected = day.wrappedValue {
            HStack {
                DatePicker(label, selection: Binding(
                    get: { selected.date() ?? Date() }, set: { day.wrappedValue = JourneyDay($0) }
                ), displayedComponents: .date)
                Button { day.wrappedValue = nil } label: {
                    Image(systemName: "xmark.circle.fill")
                }
                .buttonStyle(.borderless)
                .accessibilityLabel((zh ? "清除" : "Clear ") + label)
            }
        } else {
            Button { day.wrappedValue = suggestion ?? JourneyDay(Date()) } label: {
                LabeledContent(label, value: zh ? "未设置" : "Not set")
            }
        }
    }

    private var people: some View {
        Section(zh ? "同行人" : "Companions") {
            ForEach(draft.companions.indices, id: \.self) { index in
                HStack {
                    Text(draft.companions[index])
                    Spacer()
                    Button { draft.companions.remove(at: index) } label: {
                        Image(systemName: "minus.circle")
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel((zh ? "移除" : "Remove ") + draft.companions[index])
                }
            }
            let available = model.profile.familyMembers.filter { !draft.companions.contains($0) }
            if !available.isEmpty {
                Menu {
                    ForEach(available.indices, id: \.self) { index in
                        Button(available[index]) { draft.companions.append(available[index]) }
                    }
                } label: {
                    Label(zh ? "从家庭成员添加" : "Add family member", systemImage: "person.badge.plus")
                }
            }
            HStack {
                TextField(zh ? "其他同行人" : "Another companion", text: $companion)
                    .onSubmit(addCompanion)
                Button(zh ? "添加" : "Add", action: addCompanion)
                    .buttonStyle(.borderless)
                    .disabled(companion.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
    }

    private func addCompanion() {
        let name = companion.trimmingCharacters(in: .whitespacesAndNewlines)
        if !name.isEmpty && !draft.companions.contains(name) { draft.companions.append(name) }
        companion = ""
    }

    private func continueEditing() {
        editing = true
    }

    private func save() {
        guard !isSaving, !showNextStep, draft.hasLocation, draft.hasValidDates else { return }
        isSaving = true
        addCompanion()
        if draft.customTitle?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == true {
            draft.customTitle = nil
        }
        let journey = draft
        Task {
            defer { isSaving = false }
            do {
                if editing {
                    try await model.update(journey)
                    dismiss()
                } else {
                    try await model.add(journey)
                    showNextStep = true
                }
            } catch {
                saveError = error.localizedDescription
            }
        }
    }
}

struct CityPicker: View {
    @Environment(\.dismiss) private var dismiss
    @State private var search = ""
    let country: String
    var allowsCustomEntry = true
    let onSelect: (AtlasCity?, String) -> Void

    private var cities: [AtlasCity] {
        let query = GlobalAtlas.normalized(search)
        return GlobalAtlas.cities(in: country).filter { city in
            query.isEmpty || ([city.name] + Array(city.names.values)).contains {
                GlobalAtlas.normalized($0).contains(query)
            }
        }.sorted { $0.rank == $1.rank ? $0.name < $1.name : $0.rank > $1.rank }
    }

    var body: some View {
        NavigationStack {
            List {
                let entered = search.trimmingCharacters(in: .whitespacesAndNewlines)
                if allowsCustomEntry && !entered.isEmpty {
                    Button {
                        onSelect(nil, entered)
                    } label: {
                        Label(AppCopyProvider.currentLanguageCode == "zh" ? "使用输入的城市：\(entered)" : "Use entered city: \(entered)",
                              systemImage: "pencil")
                    }
                }
                ForEach(cities.prefix(300)) { city in
                    Button {
                        onSelect(city, city.displayName)
                    } label: {
                        Text(city.displayName)
                    }
                }
            }
            .searchable(text: $search)
            .navigationTitle(AppCopyProvider.currentLanguageCode == "zh" ? "选择城市" : "Choose city")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(AppCopyProvider.currentLanguageCode == "zh" ? "取消" : "Cancel") { dismiss() }
                }
            }
        }
    }
}

extension Journey {
    var durationLabel: String? {
        guard let days = durationDays else { return nil }
        if AppCopyProvider.currentLanguageCode == "zh" { return "\(days) 天" }
        return days == 1 ? "1 day" : "\(days) days"
    }
}
