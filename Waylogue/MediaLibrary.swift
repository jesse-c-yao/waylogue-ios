import Photos
import AVKit
import QuickLook
import SwiftUI
import UniformTypeIdentifiers

enum MediaLibrary {
    static let imageManager = PHCachingImageManager()

    static func authorize() async -> Bool {
        await withCheckedContinuation { continuation in
            PHPhotoLibrary.requestAuthorization(for: .readWrite) { status in
                continuation.resume(returning: status == .authorized || status == .limited)
            }
        }
    }

    static func albums() -> [PHAssetCollection] {
        var result: [PHAssetCollection] = []
        let user = PHAssetCollection.fetchAssetCollections(with: .album, subtype: .any, options: nil)
        user.enumerateObjects { collection, _, _ in result.append(collection) }
        let smart = PHAssetCollection.fetchAssetCollections(with: .smartAlbum, subtype: .any, options: nil)
        smart.enumerateObjects { collection, _, _ in result.append(collection) }
        return result.sorted { ($0.localizedTitle ?? "") < ($1.localizedTitle ?? "") }
    }

    static func assetCount(albumIDs: Set<String>, mediaType: PHAssetMediaType) -> Int {
        guard !albumIDs.isEmpty else { return 0 }
        let options = PHFetchOptions()
        options.predicate = NSPredicate(format: "mediaType == %d", mediaType.rawValue)
        var total = 0
        let collections = PHAssetCollection.fetchAssetCollections(withLocalIdentifiers: Array(albumIDs), options: nil)
        collections.enumerateObjects { collection, _, _ in
            total += PHAsset.fetchAssets(in: collection, options: options).count
        }
        return total
    }

    static func fetchAssets(
        albumIDs: Set<String>,
        mediaType: PHAssetMediaType? = nil,
        newestFirst: Bool = true
    ) -> [PHAsset] {
        guard !albumIDs.isEmpty else { return [] }
        let options = PHFetchOptions()
        if let mediaType {
            options.predicate = NSPredicate(format: "mediaType == %d", mediaType.rawValue)
        }
        options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: !newestFirst)]

        var seen = Set<String>()
        var assets: [PHAsset] = []
        let collections = PHAssetCollection.fetchAssetCollections(withLocalIdentifiers: Array(albumIDs), options: nil)
        collections.enumerateObjects { collection, _, _ in
            let result = PHAsset.fetchAssets(in: collection, options: options)
            result.enumerateObjects { asset, _, _ in
                if seen.insert(asset.localIdentifier).inserted {
                    assets.append(asset)
                }
            }
        }
        return assets
    }

    static func createAlbum(named name: String) async -> Bool {
        let title = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return false }
        return await withCheckedContinuation { continuation in
            PHPhotoLibrary.shared().performChanges {
                PHAssetCollectionChangeRequest.creationRequestForAssetCollection(withTitle: title)
            } completionHandler: { success, _ in
                continuation.resume(returning: success)
            }
        }
    }
}

enum MediaFilter: String, CaseIterable, Identifiable {
    case all
    case photos
    case videos

    var id: String { rawValue }

    var displayName: String {
        let zh = AppCopyProvider.currentLanguageCode == "zh"
        switch self {
        case .all: return zh ? "全部" : "All"
        case .photos: return zh ? "照片" : "Photos"
        case .videos: return zh ? "视频" : "Videos"
        }
    }
}

struct AlbumMultiPicker: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var selectedIDs: Set<String>
    let title: String

    @State private var albums: [PHAssetCollection] = []
    @State private var authorizationDenied = false
    @State private var newAlbumName = ""
    @State private var creating = false
    private let zh = AppCopyProvider.currentLanguageCode == "zh"

    var body: some View {
        NavigationStack {
            Group {
                if authorizationDenied {
                    ContentUnavailableView(
                        zh ? "无法访问相册" : "Photo access unavailable",
                        systemImage: "photo.on.rectangle.angled"
                    )
                } else {
                    List {
                        ForEach(albums, id: \.localIdentifier) { album in
                            Button {
                                toggle(album)
                            } label: {
                                HStack {
                                    Text(album.localizedTitle ?? (zh ? "未命名相册" : "Untitled album"))
                                    Spacer()
                                    if selectedIDs.contains(album.localIdentifier) {
                                        Image(systemName: "checkmark")
                                    }
                                }
                            }
                        }
                        Section {
                            HStack {
                                TextField(zh ? "新相册名称" : "New album name", text: $newAlbumName)
                                Button(zh ? "创建" : "Create") { create() }
                                    .buttonStyle(.borderless)
                                    .disabled(newAlbumName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || creating)
                            }
                        }
                    }
                }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(zh ? "取消" : "Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(zh ? "完成" : "Done") { dismiss() }
                }
            }
            .task {
                if await MediaLibrary.authorize() {
                    albums = MediaLibrary.albums()
                } else {
                    authorizationDenied = true
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private func toggle(_ album: PHAssetCollection) {
        if selectedIDs.contains(album.localIdentifier) {
            selectedIDs.remove(album.localIdentifier)
        } else {
            selectedIDs.insert(album.localIdentifier)
        }
    }

    private func create() {
        creating = true
        Task {
            let ok = await MediaLibrary.createAlbum(named: newAlbumName)
            creating = false
            if ok {
                newAlbumName = ""
                albums = MediaLibrary.albums()
            }
        }
    }
}

struct MediaGallery: View {
    let photoAlbumIDs: Set<String>
    let videoAlbumIDs: Set<String>

    @State private var filter: MediaFilter = .all
    @State private var newestFirst = true
    @State private var assets: [PHAsset] = []
    @State private var loadedCount = 30
    @State private var viewerItem: MediaViewerItem?
    private let zh = AppCopyProvider.currentLanguageCode == "zh"
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 3)
    private let pageSize = 30

    private var albumIDs: Set<String> {
        switch filter {
        case .all: return photoAlbumIDs.union(videoAlbumIDs)
        case .photos: return photoAlbumIDs
        case .videos: return videoAlbumIDs
        }
    }

    private var mediaType: PHAssetMediaType? {
        switch filter {
        case .all: return nil
        case .photos: return .image
        case .videos: return .video
        }
    }

    private var reloadID: String { "\(filter.rawValue)|\(newestFirst)" }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Menu {
                    ForEach(MediaFilter.allCases) { item in
                        Button(item.displayName) { filter = item }
                    }
                } label: {
                    Label(filter.displayName, systemImage: "line.3.horizontal.decrease.circle")
                }

                Menu {
                    Button(zh ? "最新优先" : "Newest first") { newestFirst = true }
                    Button(zh ? "最旧优先" : "Oldest first") { newestFirst = false }
                } label: {
                    Label(newestFirst ? (zh ? "最新优先" : "Newest") : (zh ? "最旧优先" : "Oldest"),
                          systemImage: "arrow.up.arrow.down")
                }

                Spacer()
            }
            .font(.caption)
            .buttonStyle(.borderless)

            LazyVGrid(columns: columns, spacing: 6) {
                ForEach(visibleAssets, id: \.localIdentifier) { asset in
                    Button {
                        viewerItem = MediaViewerItem(asset: asset)
                    } label: {
                        Color.clear
                            .aspectRatio(1, contentMode: .fit)
                            .overlay {
                                MediaThumbnail(asset: asset)
                                    .clipped()
                            }
                            .clipped()
                    }
                    .buttonStyle(.plain)
                    .onAppear {
                        if let index = visibleAssets.firstIndex(where: { $0.localIdentifier == asset.localIdentifier }),
                           index >= max(0, loadedCount - 6) {
                            loadMore()
                        }
                    }
                }
            }
            if loadedCount < assets.count {
                Button {
                    loadMore()
                } label: {
                    Text(zh ? "—— 更多 ——" : "---- more ----")
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(AppTheme.accent)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                }
                .buttonStyle(.plain)
            }
        }
        .fullScreenCover(item: $viewerItem) { item in
            MediaViewer(asset: item.asset)
        }
        .task(id: reloadID) { reload() }
    }

    private struct MediaViewerItem: Identifiable {
        let id = UUID()
        let asset: PHAsset
    }

    private struct MediaViewer: View {
        let asset: PHAsset
        @Environment(\.dismiss) private var dismiss
        @State private var fullImage: UIImage?
        @State private var player: AVPlayer?
        @State private var scale: CGFloat = 1
        @State private var lastScale: CGFloat = 1
        @State private var offset: CGSize = .zero
        @State private var lastOffset: CGSize = .zero

        var body: some View {
            ZStack {
                Color.black.ignoresSafeArea()

                if asset.mediaType == .video {
                    if let player {
                        VideoPlayer(player: player)
                    } else {
                        ProgressView().tint(.white)
                    }
                } else if let fullImage {
                    zoomableImage(fullImage)
                } else {
                    ProgressView().tint(.white)
                }
            }
            .overlay(alignment: .topTrailing) {
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.largeTitle)
                        .foregroundStyle(.white.opacity(0.85))
                }
                .padding()
            }
            .statusBarHidden(true)
            .onAppear {
                AppDelegate.mediaViewerIsActive = true
                load()
            }
            .onDisappear {
                AppDelegate.mediaViewerIsActive = false
                player?.pause()
            }
        }

        private func zoomableImage(_ image: UIImage) -> some View {
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .scaleEffect(scale)
                .offset(offset)
                .gesture(magnifyGesture)
                .simultaneousGesture(dragGesture)
                .onTapGesture(count: 2) { resetZoom() }
        }

        private var magnifyGesture: some Gesture {
            MagnifyGesture()
                .onChanged { value in
                    scale = min(max(lastScale * value.magnification, 1), 4)
                }
                .onEnded { _ in
                    lastScale = scale
                    if scale <= 1 {
                        withAnimation(.spring()) {
                            offset = .zero
                            lastOffset = .zero
                        }
                    }
                }
        }

        private var dragGesture: some Gesture {
            DragGesture()
                .onChanged { value in
                    guard scale > 1 else { return }
                    offset = CGSize(
                        width: lastOffset.width + value.translation.width,
                        height: lastOffset.height + value.translation.height
                    )
                }
                .onEnded { _ in
                    lastOffset = offset
                }
        }

        private func resetZoom() {
            withAnimation(.spring()) {
                scale = 1
                lastScale = 1
                offset = .zero
                lastOffset = .zero
            }
        }

        private func load() {
            if asset.mediaType == .video {
                let options = PHVideoRequestOptions()
                options.deliveryMode = .highQualityFormat
                options.isNetworkAccessAllowed = true
                MediaLibrary.imageManager.requestAVAsset(forVideo: asset, options: options) { avAsset, _, _ in
                    DispatchQueue.main.async {
                        guard let avAsset else { return }
                        player = AVPlayer(playerItem: AVPlayerItem(asset: avAsset))
                    }
                }
            } else {
                let options = PHImageRequestOptions()
                options.deliveryMode = .highQualityFormat
                options.isNetworkAccessAllowed = true
                MediaLibrary.imageManager.requestImage(
                    for: asset,
                    targetSize: PHImageManagerMaximumSize,
                    contentMode: .aspectFit,
                    options: options
                ) { image, _ in
                    DispatchQueue.main.async { fullImage = image }
                }
            }
        }
    }

    private var visibleAssets: [PHAsset] {
        Array(assets.prefix(loadedCount))
    }

    private func reload() {
        assets = MediaLibrary.fetchAssets(albumIDs: albumIDs, mediaType: mediaType, newestFirst: newestFirst)
        loadedCount = min(pageSize, assets.count)
    }

    private func loadMore() {
        loadedCount = min(loadedCount + pageSize, assets.count)
    }
}

struct MediaThumbnail: View {
    let asset: PHAsset
    @State private var image: UIImage?

    var body: some View {
        ZStack {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                Rectangle()
                    .fill(Color.secondary.opacity(0.25))
            }
            if asset.mediaType == .video {
                Image(systemName: "play.circle.fill")
                    .font(.title2)
                    .foregroundStyle(.white)
                    .shadow(radius: 2)
            }
        }
        .clipped()
        .onAppear(perform: load)
    }

    private func load() {
        guard image == nil else { return }
        MediaLibrary.imageManager.requestImage(
            for: asset,
            targetSize: CGSize(width: 240, height: 240),
            contentMode: .aspectFill,
            options: nil
        ) { result, _ in
            if let result {
                DispatchQueue.main.async {
                    image = result
                }
            }
        }
    }
}
