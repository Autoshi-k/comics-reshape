import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @EnvironmentObject var store: HeaderFooterStore
    @State private var model: ImageModel?
    /// Processor output at full resolution, before any platform preset is applied.
    @State private var processed: ProcessedComic?
    /// Bumped on every new processing run, so late results from an older run are dropped.
    @State private var processRun = 0
    /// What is previewed and saved: the files the selected platform preset produces.
    @State private var exports: [ExportFile] = []
    @AppStorage("platformPresetID") private var presetID: String = PlatformPreset.default.id
    @State private var isProcessing = false
    @State private var isDragOver = false

    var body: some View {
        GeometryReader { geo in
            HStack(spacing: 0) {
                columnA
                    .frame(width: geo.size.width * 0.40)
                Divider()
                columnB
                    .frame(width: geo.size.width * 0.28)
                Divider()
                columnC
            }
        }
        .frame(minWidth: 960, minHeight: 580)
        .onChange(of: store.layoutVersion) {
            if let m = model { runProcessor(on: m) }
        }
        .onChange(of: presetID) {
            applyPreset()
        }
    }

    // MARK: - Column A: input + header/footer settings

    private var columnA: some View {
        VStack(spacing: 0) {
            headerFooterSection
            Divider()
            presetSection
            Divider()
            if let model {
                inputImageSection(model: model)
            } else {
                dropZone
            }
        }
        .frame(maxHeight: .infinity, alignment: .top)
    }

    // MARK: - Column B: output image preview

    private var columnB: some View {
        ZStack {
            CheckerboardBackground()
            if isProcessing {
                VStack(spacing: 8) {
                    ProgressView()
                    Text(processed == nil ? "Detecting squares…" : "Fitting to platform…")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            } else if !exports.isEmpty {
                ScrollView(.vertical) {
                    VStack(spacing: 16) {
                        ForEach(Array(exports.enumerated()), id: \.offset) { _, file in
                            VStack(spacing: 4) {
                                Image(nsImage: file.image)
                                    .resizable()
                                    .scaledToFit()
                                    .shadow(radius: 1)
                                Text("\(file.name) · \(pixelSize(file.image))")
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .padding(8)
                }
            } else {
                Text(model == nil ? "Load an image to see output" : "Processing…")
                    .font(.callout)
                    .foregroundStyle(.tertiary)
                    .multilineTextAlignment(.center)
                    .padding()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Column C: output details + download

    private var columnC: some View {
        VStack(spacing: 0) {
            columnHeader("Output Details")
            Divider()
            if !exports.isEmpty {
                ScrollView {
                    infoTable(rows: outputInfoRows())
                }
            } else {
                Spacer()
                Text("No output yet")
                    .font(.callout)
                    .foregroundStyle(.tertiary)
                Spacer()
            }
            Divider()
            downloadBar
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Header & Footer section (top of column A)

    private var headerFooterSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            columnHeader("Header & Footer")
            Divider()
            slotRow(
                label: "Header",
                image: store.headerImage,
                onSet:    { pickImage { store.setHeader($0) } },
                onRemove: { store.removeHeader() }
            )
            Divider().padding(.leading, 16)
            slotRow(
                label: "Footer",
                image: store.footerImage,
                onSet:    { pickImage { store.setFooter($0) } },
                onRemove: { store.removeFooter() }
            )
        }
    }

    private func slotRow(label: String, image: NSImage?, onSet: @escaping () -> Void, onRemove: @escaping () -> Void) -> some View {
        HStack(spacing: 10) {
            Text(label)
                .font(.callout)
                .foregroundStyle(.secondary)
                .frame(width: 50, alignment: .leading)

            if let image {
                Image(nsImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 64, height: 38)
                    .clipped()
                    .clipShape(RoundedRectangle(cornerRadius: 4))
                    .overlay(RoundedRectangle(cornerRadius: 4).stroke(Color.secondary.opacity(0.3), lineWidth: 0.5))
            } else {
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color.secondary.opacity(0.08))
                    .frame(width: 64, height: 38)
                    .overlay(Text("None").font(.caption2).foregroundStyle(.tertiary))
            }

            Spacer()
            Button("Set…", action: onSet).controlSize(.small).buttonStyle(.bordered)
            if image != nil {
                Button("Remove", action: onRemove).controlSize(.small).buttonStyle(.bordered).tint(.red)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }

    // MARK: - Platform preset section (column A)

    private var selectedPreset: PlatformPreset { PlatformPreset.preset(withID: presetID) }

    private var presetSection: some View {
        HStack(spacing: 10) {
            Text("Platform")
                .font(.callout)
                .foregroundStyle(.secondary)
                .frame(width: 60, alignment: .leading)
            Picker("Platform", selection: $presetID) {
                ForEach(PlatformPreset.all) { preset in
                    Text(preset.name).tag(preset.id)
                }
            }
            .labelsHidden()
            .pickerStyle(.menu)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }

    // MARK: - Input image section (column A, when image is loaded)

    private func inputImageSection(model: ImageModel) -> some View {
        ScrollView {
            VStack(spacing: 0) {
                // Preview
                ZStack(alignment: .topTrailing) {
                    ZStack {
                        CheckerboardBackground()
                        Image(nsImage: model.nsImage)
                            .resizable()
                            .scaledToFit()
                            .padding(12)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 240)

                    Button {
                        self.model = nil
                        self.processRun += 1
                        self.processed = nil
                        self.exports = []
                        self.isProcessing = false
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                            .imageScale(.large)
                    }
                    .buttonStyle(.plain)
                    .padding(8)
                    .help("Clear image")
                }

                Divider()
                columnHeader("Image Details")
                Divider()
                infoTable(rows: inputInfoRows(model: model))
            }
        }
    }

    // MARK: - Drop zone (column A, when no image is loaded)

    private var dropZone: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(
                    isDragOver ? Color.accentColor : Color.secondary.opacity(0.35),
                    style: StrokeStyle(lineWidth: 2, dash: [8, 5])
                )
                .background(
                    RoundedRectangle(cornerRadius: 16)
                        .fill(isDragOver ? Color.accentColor.opacity(0.07) : Color.clear)
                )
                .animation(.easeInOut(duration: 0.15), value: isDragOver)

            VStack(spacing: 14) {
                Image(systemName: "photo.on.rectangle.angled")
                    .font(.system(size: 44))
                    .foregroundStyle(isDragOver ? Color.accentColor : Color.secondary)
                Text("Drop an image here")
                    .font(.title3)
                Text("PNG, JPEG, TIFF, WebP, HEIC…")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                Button("Or choose a file…") { openPanel() }
                    .buttonStyle(.bordered)
                    .padding(.top, 2)
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onDrop(of: [.image, .fileURL], isTargeted: $isDragOver, perform: handleDrop)
    }

    // MARK: - Shared UI helpers

    private func columnHeader(_ title: String) -> some View {
        HStack {
            Text(title)
                .font(.headline)
            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }

    private func infoTable(rows: [(String, String)]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.offset) { idx, row in
                if idx > 0 { Divider().padding(.leading, 16) }
                HStack {
                    Text(row.0)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .frame(width: 120, alignment: .leading)
                    Text(row.1)
                        .font(.callout.monospacedDigit())
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Spacer()
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 7)
            }
        }
        .padding(.vertical, 4)
    }

    private var downloadBar: some View {
        HStack {
            Spacer()
            Menu {
                Button("Save as PNG…")  { saveOutput(as: .png) }
                Button("Save as JPEG…") { saveOutput(as: .jpeg) }
            } label: {
                Label("Download Output", systemImage: "arrow.down.circle.fill")
                    .font(.callout.weight(.medium))
            }
            .menuStyle(.borderedButton)
            .fixedSize()
            .disabled(exports.isEmpty || isProcessing)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }

    // MARK: - Info row data

    private func inputInfoRows(model: ImageModel) -> [(String, String)] {[
        ("Filename",      model.filename),
        ("Format",        model.format),
        ("File Size",     model.fileSizeFormatted),
        ("Dimensions",    model.dimensionsFormatted),
        ("Resolution",    model.dpiFormatted),
        ("Color Space",   model.colorSpace),
        ("Bit Depth",     "\(model.bitsPerComponent) bpc · \(model.bitsPerPixel) bpp"),
        ("Alpha Channel", model.hasAlpha ? "Yes" : "No"),
    ]}

    /// Platform, then one row per file the download will write, with its pixel size.
    private func outputInfoRows() -> [(String, String)] {
        var rows: [(String, String)] = [
            ("Platform", selectedPreset.name),
            ("Files",    "\(exports.count)"),
        ]
        rows += exports.map { ("\($0.name).png", pixelSize($0.image)) }
        return rows
    }

    private func pixelSize(_ image: NSImage) -> String {
        guard let cg = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return "—" }
        return "\(cg.width) × \(cg.height) px"
    }

    // MARK: - Download

    /// Asks for a folder, then writes exactly the files the selected preset produces:
    /// "webtoon" for a Webtoon strip, "1", "2", … (reading order) for Instagram single panels, or both.
    private func saveOutput(as format: SaveFormat) {
        guard !exports.isEmpty else { return }
        let files = exports
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = "Save Here"
        panel.message = "Choose a folder for the \(selectedPreset.name) files"
        guard panel.runModal() == .OK, let folder = panel.url else { return }

        let ext = format == .png ? "png" : "jpg"
        var failed: [String] = []
        for file in files {
            let fileName = "\(file.name).\(ext)"
            let data = format == .png ? file.image.pngData() : file.image.jpegData(compressionQuality: 0.92)
            do {
                guard let data else { throw CocoaError(.fileWriteUnknown) }
                try data.write(to: folder.appendingPathComponent(fileName))
            } catch {
                failed.append(fileName)
            }
        }
        if !failed.isEmpty { showSaveFailure(failed, folder: folder) }
    }

    /// Writes can fail (disk full, a locked folder, or the App Sandbox refusing access), so never fail silently.
    private func showSaveFailure(_ fileNames: [String], folder: URL) {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = fileNames.count == 1
            ? "Couldn't save \(fileNames[0])"
            : "Couldn't save \(fileNames.count) files"
        alert.informativeText = "Comics Reshape couldn't write to \"\(folder.lastPathComponent)\". "
            + "Check that the disk has space and the folder isn't locked, then try again or choose another folder."
            + (fileNames.count > 1 ? "\n\nNot saved: " + fileNames.joined(separator: ", ") : "")
        alert.runModal()
    }

    // MARK: - Image loading & processing

    private func handleDrop(_ providers: [NSItemProvider]) -> Bool {
        for provider in providers {
            if provider.hasItemConformingToTypeIdentifier(UTType.image.identifier) {
                provider.loadFileRepresentation(forTypeIdentifier: UTType.image.identifier) { url, _ in
                    guard let url else { return }
                    DispatchQueue.main.async { loadAndProcess(url: url) }
                }
                return true
            }
            if provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
                provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier) { item, _ in
                    let url: URL? = {
                        if let data = item as? Data { return URL(dataRepresentation: data, relativeTo: nil) }
                        if let u = item as? URL { return u }
                        return nil
                    }()
                    guard let url else { return }
                    DispatchQueue.main.async { loadAndProcess(url: url) }
                }
                return true
            }
        }
        return false
    }

    private func pickImage(then assign: @escaping (NSImage) -> Void) {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url,
              let image = NSImage(contentsOf: url) else { return }
        assign(image)
    }

    private func openPanel() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url {
            loadAndProcess(url: url)
        }
    }

    private func loadAndProcess(url: URL) {
        model = loadImageModel(from: url)
        if let m = model { runProcessor(on: m) }
    }

    private func runProcessor(on m: ImageModel) {
        processRun += 1
        let run = processRun
        isProcessing = true
        processed = nil
        exports = []
        let header = store.headerImage
        let footer = store.footerImage
        let preset = selectedPreset
        DispatchQueue.global(qos: .userInitiated).async {
            let result = processImage(m.nsImage, header: header, footer: footer)
            let files = renderExports(result, page: m.nsImage, preset: preset)
            DispatchQueue.main.async {
                guard run == processRun else { return }   // a newer image or header/footer change took over
                processed = result
                if preset.id == presetID {
                    exports = files
                    isProcessing = false
                } else {
                    applyPreset()   // the preset changed while we were detecting
                }
            }
        }
    }

    /// Re-renders the already-processed output for the selected preset. Panel detection is not re-run.
    private func applyPreset() {
        guard let result = processed, let page = model?.nsImage else { return }
        let run = processRun
        let preset = selectedPreset
        isProcessing = true
        DispatchQueue.global(qos: .userInitiated).async {
            let files = renderExports(result, page: page, preset: preset)
            DispatchQueue.main.async {
                guard run == processRun, preset.id == presetID else { return }   // superseded
                exports = files
                isProcessing = false
            }
        }
    }
}

private enum SaveFormat { case png, jpeg }
