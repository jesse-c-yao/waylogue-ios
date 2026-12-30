import SwiftUI
import Photos
import WaylogueData

struct JourneyEditorView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var model: AppModel
    @State private var draft: Journey
    @State private var stops: [JourneyStop]
    @State private var choosingCountry = false
    @State private var choosingCity = false
    @State private var editingStopIndex = 0
    @State private var showingMemberEditor = false
    @State private var showingPhotoAlbums = false
    @State private var showingVideoAlbums = false
    @State private var photoAlbumIDs: Set<String>
    @State private var videoAlbumIDs: Set<String>
    @State private var editing: Bool
    @State private var isSaving = false
    @State private var showNextStep = false
    @State private var saveError: String?
    private let zh = AppCopyProvider.currentLanguageCode == "zh"

    init(journey: Journey? = nil, initialCountry: MapCountry? = nil) {
        _editing = State(initialValue: journey != nil)
        let base = journey ?? Journey(destination: "")
        let initialStops: [JourneyStop]
        if let journey, !journey.resolvedStops.isEmpty {
            initialStops = journey.resolvedStops
        } else if let initialCountry {
            initialStops = [Self.stop(for: initialCountry)]
        } else {
            initialStops = [JourneyStop(countryCode: "", countryCodeAlpha2: "", cityCode: nil, destination: "")]
        }
        _draft = State(initialValue: base)
        _stops = State(initialValue: initialStops)
        _photoAlbumIDs = State(initialValue: Set(base.photoAlbumIDs ?? []))
        _videoAlbumIDs = State(initialValue: Set(base.videoAlbumIDs ?? []))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section(zh ? "标题" : "Title") {
                    TextField(zh ? "自动生成" : "Automatic title", text: Binding(
                        get: { previewTitle }, set: { draft.title = $0 }
                    ), axis: .vertical)
                    if draft.customTitle != nil {
                        Button(zh ? "恢复自动标题" : "Use automatic title") { draft.customTitle = nil }
                    }
                }
                location
                Section(zh ? "日期" : "Dates") {
                    dayPicker(zh ? "开始" : "From", day: $draft.startDate, suggestion: draft.endDate)
                    dayPicker(zh ? "结束" : "To", day: $draft.endDate, suggestion: draft.startDate)
                    if let duration = draft.durationLabel {
                        LabeledContent(zh ? "时长" : "Duration", value: duration)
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
                }
                Section {
                    Button { showingPhotoAlbums = true } label: {
                        LabeledContent(zh ? "照片" : "Photos", value: zh ? "\(photoCount) 张" : "\(photoCount)")
                    }
                    Button { showingVideoAlbums = true } label: {
                        LabeledContent(zh ? "视频" : "Videos", value: zh ? "\(videoCount) 个" : "\(videoCount)")
                    }
                } header: {
                    Text(zh ? "媒体关联" : "Media links")
                } footer: {
                    Text(zh ? "选择要关联的相册，这里只显示数量。" : "Choose albums to link; this page only shows counts.")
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
                        .disabled(isSaving || showNextStep || !hasValidStops)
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
                CountryPicker { country in
                    apply(country, toStopAt: editingStopIndex)
                }
            }
            .sheet(isPresented: $choosingCity) {
                let country = stops.indices.contains(editingStopIndex) ? stops[editingStopIndex].countryCodeAlpha2 : ""
                CityPicker(country: country) { city, name in
                    apply(city: city, name: name, toStopAt: editingStopIndex)
                }
            }
            .sheet(isPresented: $showingMemberEditor) {
                MemberEditor(member: LocalMember(name: "", relationship: MemberRelationship.family.rawValue),
                             customGroups: model.profile.memberGroups) { newMember in
                    addMemberAndCompanion(newMember)
                }
            }
            .sheet(isPresented: $showingPhotoAlbums) {
                AlbumMultiPicker(selectedIDs: $photoAlbumIDs, title: zh ? "选择照片相册" : "Select photo albums")
            }
            .sheet(isPresented: $showingVideoAlbums) {
                AlbumMultiPicker(selectedIDs: $videoAlbumIDs, title: zh ? "选择视频相册" : "Select video albums")
            }
        }
        .preferredColorScheme(.dark)
        .tint(AppTheme.accent)
    }

    private var location: some View {
        Section(zh ? "地点" : "Location") {
            ForEach(stops.indices, id: \.self) { index in
                let stop = stops[index]
                Button {
                    editingStopIndex = index
                    choosingCountry = true
                } label: {
                    LabeledContent(zh ? "国家或地区" : "Country or region",
                                   value: localizedCountryName(for: stop))
                }
                if stop.countryCodeAlpha2 != "SG" || stop.destination.isEmpty {
                    Button {
                        editingStopIndex = index
                        choosingCity = true
                    } label: {
                        LabeledContent(zh ? "城市" : "City",
                                       value: stop.destination.isEmpty ? (zh ? "选择" : "Select") : stop.destination)
                    }
                    .disabled(stop.countryCode.isEmpty)
                }
                if stops.count > 1 {
                    Button(role: .destructive) {
                        removeStop(at: index)
                    } label: {
                        Label(zh ? "移除该地点" : "Remove location", systemImage: "minus.circle")
                    }
                }
            }
            Button {
                addStop()
            } label: {
                Label(zh ? "添加地点" : "Add location", systemImage: "plus.circle")
            }
        }
    }

    @ViewBuilder
    private func dayPicker(_ label: String, day: Binding<JourneyDay?>, suggestion: JourneyDay?) -> some View {
        HStack {
            DatePicker(label, selection: Binding(
                get: { day.wrappedValue?.date() ?? suggestion?.date() ?? Date() },
                set: { day.wrappedValue = JourneyDay($0) }
            ), displayedComponents: .date)
            .datePickerStyle(.compact)
            if day.wrappedValue != nil {
                Button { day.wrappedValue = nil } label: {
                    Image(systemName: "xmark.circle.fill")
                }
                .buttonStyle(.borderless)
                .accessibilityLabel((zh ? "清除" : "Clear ") + label)
            }
        }
    }

    private var people: some View {
        Section(zh ? "同行人" : "Companions") {
            ForEach(draft.companions.indices, id: \.self) { index in
                HStack {
                    Text(companionDisplayName(draft.companions[index]))
                    Spacer()
                    Button { draft.companions.remove(at: index) } label: {
                        Image(systemName: "minus.circle")
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel((zh ? "移除" : "Remove ") + draft.companions[index])
                }
            }
            Menu {
                ForEach(model.profile.members) { member in
                    if !draft.companions.contains(member.name) {
                        Button(memberDisplayName(member)) {
                            draft.companions.append(member.name)
                        }
                    }
                }
                Divider()
                Button {
                    showingMemberEditor = true
                } label: {
                    Label(zh ? "添加成员" : "Add member", systemImage: "person.badge.plus")
                }
            } label: {
                Label(zh ? "从成员添加" : "Add from members", systemImage: "person.badge.plus")
            }
        }
    }

    private var hasValidStops: Bool {
        !stops.isEmpty && stops.allSatisfy {
            !$0.countryCode.isEmpty && !$0.destination.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
    }

    private var photoCount: Int {
        MediaLibrary.assetCount(albumIDs: photoAlbumIDs, mediaType: .image)
    }

    private var videoCount: Int {
        MediaLibrary.assetCount(albumIDs: videoAlbumIDs, mediaType: .video)
    }

    private var previewTitle: String {
        var journey = draft
        journey.stops = stops
        if let first = stops.first {
            journey.destination = first.destination
            journey.countryCode = first.countryCode.isEmpty ? nil : first.countryCode
            journey.countryCodeAlpha2 = first.countryCodeAlpha2.isEmpty ? nil : first.countryCodeAlpha2
            journey.cityCode = first.cityCode
        }
        return journey.title
    }

    private static func stop(for country: MapCountry) -> JourneyStop {
        var stop = JourneyStop(countryCode: country.id, countryCodeAlpha2: country.alpha2,
                               cityCode: nil, destination: "")
        if country.alpha2 == "SG" {
            let city = GlobalAtlas.city(named: "Singapore", in: "SG")
            stop.destination = city?.displayName ?? country.name
            stop.cityCode = city?.id
        }
        return stop
    }

    private func localizedCountryName(for stop: JourneyStop) -> String {
        guard !stop.countryCodeAlpha2.isEmpty else { return zh ? "选择" : "Select" }
        let locale = Locale(identifier: AppCopyProvider.currentLanguageCode)
        return locale.localizedString(forRegionCode: stop.countryCodeAlpha2) ?? stop.countryCode
    }

    private func apply(_ country: MapCountry, toStopAt index: Int) {
        guard stops.indices.contains(index) else { return }
        var stop = stops[index]
        if stop.countryCode != country.id {
            stop.destination = ""
            stop.cityCode = nil
        }
        stop.countryCode = country.id
        stop.countryCodeAlpha2 = country.alpha2
        if country.alpha2 == "SG", stop.destination.isEmpty {
            let city = GlobalAtlas.city(named: "Singapore", in: "SG")
            stop.destination = city?.displayName ?? country.name
            stop.cityCode = city?.id
        }
        stops[index] = stop
    }

    private func apply(city: AtlasCity?, name: String, toStopAt index: Int) {
        guard stops.indices.contains(index) else { return }
        var stop = stops[index]
        stop.cityCode = city?.id
        stop.destination = name
        stops[index] = stop
    }

    private func addStop() {
        let template = stops.last(where: { !$0.countryCode.isEmpty }) ?? stops.first
        stops.append(JourneyStop(countryCode: template?.countryCode ?? "",
                                 countryCodeAlpha2: template?.countryCodeAlpha2 ?? "",
                                 cityCode: nil, destination: ""))
    }

    private func removeStop(at index: Int) {
        guard stops.count > 1, stops.indices.contains(index) else { return }
        stops.remove(at: index)
    }

    private func memberDisplayName(_ member: LocalMember) -> String {
        member.name + " · " + MemberRelationship.displayName(for: member.relationship)
    }

    private func companionDisplayName(_ name: String) -> String {
        guard let member = model.profile.members.first(where: { $0.name == name }) else { return name }
        return memberDisplayName(member)
    }

    private func addMemberAndCompanion(_ member: LocalMember) {
        var profile = model.profile
        if let index = profile.members.firstIndex(where: { $0.id == member.id }) {
            profile.members[index] = member
        } else {
            profile.members.append(member)
        }
        profile.familyMembers = profile.members.map(\.name)
        do {
            try model.saveProfile(profile)
            if !draft.companions.contains(member.name) { draft.companions.append(member.name) }
            showingMemberEditor = false
        } catch {
            saveError = error.localizedDescription
        }
    }

    private func continueEditing() {
        editing = true
    }

    private func save() {
        guard !isSaving, !showNextStep, hasValidStops else { return }
        if draft.startDate == nil || draft.endDate == nil {
            saveError = zh ? "请选择开始和结束日期。" : "Start and end dates are required."
            return
        }
        if !draft.hasValidDates {
            saveError = zh ? "结束日期不能早于开始日期。" : "End date must be on or after the start date."
            return
        }
        isSaving = true
        var journey = draft
        journey.stops = stops
        if let first = stops.first {
            journey.destination = first.destination
            journey.countryCode = first.countryCode.isEmpty ? nil : first.countryCode
            journey.countryCodeAlpha2 = first.countryCodeAlpha2.isEmpty ? nil : first.countryCodeAlpha2
            journey.cityCode = first.cityCode
        } else {
            journey.destination = ""
            journey.countryCode = nil
            journey.countryCodeAlpha2 = nil
            journey.cityCode = nil
        }
        journey.photoAlbumIDs = photoAlbumIDs.isEmpty ? nil : Array(photoAlbumIDs)
        journey.videoAlbumIDs = videoAlbumIDs.isEmpty ? nil : Array(videoAlbumIDs)
        if journey.customTitle?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == true {
            journey.customTitle = nil
        }
        if !editing && journey.notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            journey.notes = autoNote() ?? ""
        }
        let journeyToSave = journey
        Task {
            defer { isSaving = false }
            do {
                if editing {
                    try await model.update(journeyToSave)
                    dismiss()
                } else {
                    try await model.add(journeyToSave)
                    showNextStep = true
                }
            } catch {
                saveError = error.localizedDescription
            }
        }
    }

    private func autoNote() -> String? {
        guard let location = noteLocation() else { return nil }
        let groups = noteCompanionGroups()
        let subject: String
        switch groups.count {
        case 0: subject = ""
        case 1: subject = "与\(groups[0])一起的"
        case 2: subject = "与\(groups[0])和\(groups[1])一起的"
        default:
            let head = groups.dropLast().joined(separator: "、")
            subject = "与\(head)和\(groups.last!)一起的"
        }
        return subject + location + "之旅"
    }

    private func noteLocation() -> String? {
        guard let first = stops.first else { return nil }
        let isHome = first.countryCode == model.profile.homeCountry.id
        if isHome {
            let city = first.destination.trimmingCharacters(in: .whitespacesAndNewlines)
            return city.isEmpty ? nil : city
        }
        guard !first.countryCodeAlpha2.isEmpty else { return nil }
        let locale = Locale(identifier: AppCopyProvider.currentLanguageCode)
        let country = locale.localizedString(forRegionCode: first.countryCodeAlpha2) ?? first.countryCode
        return country.isEmpty ? nil : country
    }

    private func noteCompanionGroups() -> [String] {
        var labels: [String] = []
        for name in draft.companions {
            let label: String
            if let member = model.profile.members.first(where: { $0.name == name }),
               let relationship = MemberRelationship(rawValue: member.relationship ?? "") {
                label = relationship.displayName
            } else {
                label = name
            }
            let trimmed = label.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty && !labels.contains(trimmed) {
                labels.append(trimmed)
            }
        }
        return labels
    }
}

struct CountryPicker: View {
    @Environment(\.dismiss) private var dismiss
    @State private var search = ""
    let onSelect: (MapCountry) -> Void
    private let zh = AppCopyProvider.currentLanguageCode == "zh"

    private var countries: [MapCountry] {
        let query = GlobalAtlas.normalized(search)
        return CountryCodes.all.filter { country in
            query.isEmpty || GlobalAtlas.normalized(country.name).contains(query)
        }
    }

    var body: some View {
        NavigationStack {
            List {
                ForEach(countries) { country in
                    Button {
                        onSelect(country)
                        dismiss()
                    } label: {
                        Text(country.name)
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
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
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
                        dismiss()
                    } label: {
                        Label(AppCopyProvider.currentLanguageCode == "zh" ? "使用输入的城市：\(entered)" : "Use entered city: \(entered)",
                              systemImage: "pencil")
                    }
                }
                ForEach(cities.prefix(300)) { city in
                    Button {
                        onSelect(city, city.displayName)
                        dismiss()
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
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}

extension Journey {
    var durationLabel: String? {
        guard let days = durationDays else { return nil }
        if AppCopyProvider.currentLanguageCode == "zh" { return "\(days) 天" }
        return days == 1 ? "1 day" : "\(days) days"
    }
}
