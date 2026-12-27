import SwiftUI
import UniformTypeIdentifiers

struct PhotoCharmEditor: View {
    let charm: Charm
    let onSaved: () -> Void
    let onRemoved: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var prints: [PhotoPrintDraft] = []
    @State private var selectedPrint = 0
    @State private var crop = PhotoCrop()
    @State private var note = ""
    @State private var design: LocketDesign = .heart
    @State private var prepared: PreparedPhoto?
    @State private var source: CGImage?
    @State private var preview: NSImage?
    @State private var error: String?
    @State private var loading = false
    @State private var dragOrigin: PhotoCrop?
    @FocusState private var previewFocused: Bool
    @StateObject private var ritual = PhotoRitualState()
    private let store = PhotoCharmStore.shared
    private var canSave: Bool {
        guard !loading, PhotoFonts.noteFits(note) else { return false }
        if charm == .photoPrint { return (!prints.isEmpty || store.record(charm) != nil) && prints.enumerated().allSatisfy { $0.offset == selectedPrint || PhotoFonts.noteFits($0.element.note) } }
        return source != nil
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 6) {
                Text(charm == .photoPrint ? "A moment to hang on to" : "Someone to keep close")
                    .font(.title2.weight(.semibold))
                Label("Your photo stays on this computer", systemImage: "lock")
                    .font(.callout).foregroundStyle(.secondary)
            }
            if charm == .locket { designPicker } else { printPicker }
            VStack(spacing: 10) {
                photoPreview
                Text(source == nil ? "Make it yours with a favourite photo" : "Drag your photo to find the right spot")
                    .font(.callout).foregroundStyle(.secondary)
                HStack {
                    Button { choose() } label: {
                        Label(source == nil ? "Choose photo…" : "Change photo…", systemImage: "photo")
                    }.disabled(loading)
                    if loading { ProgressView().controlSize(.small) }
                    Spacer()
                    Button("Reset") { crop = PhotoCrop(); updatePreview() }
                        .buttonStyle(.borderless).foregroundStyle(.secondary)
                        .disabled(source == nil || loading)
                }
            }
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 16).fill(Color.primary.opacity(0.035)))
            HStack(spacing: 12) {
                Text("Zoom").font(.callout)
                Slider(value: $crop.zoom, in: 1...6)
                    .accessibilityLabel("Zoom")
                    .onChange(of: crop.zoom) { _, _ in updatePreview() }
                Text(String(format: "%.1f×", crop.zoom))
                    .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                    .frame(width: 36, alignment: .trailing)
            }.disabled(source == nil || loading)
            if charm == .photoPrint {
                VStack(alignment: .leading, spacing: 7) {
                    HStack {
                        Text("A little note").font(.callout.weight(.medium))
                        Text("Optional").font(.caption).foregroundStyle(.secondary)
                    }
                    TextField("A few words to remember", text: $note)
                        .textFieldStyle(.roundedBorder)
                        .accessibilityLabel("Handwritten note, up to 24 characters")
                    if !PhotoFonts.noteFits(note) {
                        Text("A shorter note will fit the paper better. Try a few words.")
                            .font(.caption).foregroundStyle(.red)
                    }
                }
            }
            if let error { Text(error).font(.callout).foregroundStyle(.red).fixedSize(horizontal: false, vertical: true) }
            Divider()
            HStack(spacing: 10) {
                if (charm == .photoPrint && !prints.isEmpty) || (charm == .locket && store.record(charm) != nil) {
                    Button("Remove photo", role: .destructive) {
                        if charm == .photoPrint { removePrint() }
                        else { do { try store.remove(charm); onRemoved(); dismiss() } catch { self.error = error.localizedDescription } }
                    }.buttonStyle(.borderless).disabled(loading)
                }
                Spacer()
                Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
                Button(charm == .photoPrint ? "Save photos" : "Hang this photo") {
                    do {
                        if charm == .photoPrint {
                            stashPrint()
                            if prints.isEmpty { try store.remove(charm); onRemoved() }
                            else { try store.savePrints(prints); onSaved() }
                        } else { try store.save(charm, photo: prepared, crop: crop, note: note, design: design); onSaved() }
                        dismiss()
                    } catch { self.error = error.localizedDescription }
                }.buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction).disabled(!canSave)
            }
        }
        .padding(24).frame(width: 510)
        .onAppear {
            prints = store.printDrafts()
            design = store.locketDesign
            source = store.original(charm)
            crop = store.record(charm)?.crop ?? PhotoCrop()
            note = store.record(charm)?.note ?? ""
            updatePreview()
        }
    }
    private var designPicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Locket design").font(.callout.weight(.medium))
            HStack(spacing: 10) {
                ForEach(LocketDesign.allCases) { option in
                    Button { design = option; dragOrigin = nil } label: {
                        VStack(spacing: 4) {
                            if let image = PhotoCharmView.lid(for: option) {
                                Image(nsImage: image).resizable().scaledToFit().frame(width: 50, height: 50)
                            }
                            Text(option.title).font(.caption)
                        }
                        .frame(maxWidth: .infinity).padding(.vertical, 7)
                        .background(RoundedRectangle(cornerRadius: 10).fill(Color.accentColor.opacity(design == option ? 0.12 : 0.025)))
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(design == option ? Color.accentColor : Color.primary.opacity(0.1), lineWidth: design == option ? 1.5 : 1))
                    }
                    .buttonStyle(.plain).accessibilityLabel(option.title)
                    .accessibilityAddTraits(design == option ? .isSelected : [])
                }
            }.disabled(loading)
        }
    }
    private var photoPreview: some View {
        PhotoCharmView(charm: charm, state: ritual, previewImage: preview, previewNote: note, previewDesign: design,
                       fixedAngle: charm == .locket ? 145 : nil, displayScale: charm == .locket ? 2 : 1.7)
            .offset(x: charm == .locket ? design.previewOffset : 0)
            .frame(maxWidth: .infinity).frame(height: charm == .locket ? 248 : 218)
            .contentShape(Rectangle())
            .focusable(source != nil)
            .focusEffectDisabled()
            .focused($previewFocused)
            .overlay(RoundedRectangle(cornerRadius: 12)
                .stroke(Color.accentColor.opacity(previewFocused ? 0.45 : 0), lineWidth: 1.5)
                .allowsHitTesting(false))
            .accessibilityLabel("Photo position")
            .accessibilityHint("Drag to position. Use arrow keys for fine adjustments.")
            .onMoveCommand { direction in
                guard source != nil, !loading else { return }
                switch direction {
                case .left: crop.x += 0.015
                case .right: crop.x -= 0.015
                case .up: crop.y += 0.015
                case .down: crop.y -= 0.015
                @unknown default: break
                }
                crop.x = min(1, max(0, crop.x)); crop.y = min(1, max(0, crop.y))
                updatePreview()
            }
            .onHover { hovering in
                if hovering && source != nil { NSCursor.openHand.set() } else { NSCursor.arrow.set() }
            }
            .gesture(DragGesture().onChanged { value in
                guard let source, !loading else { return }
                if dragOrigin == nil { dragOrigin = crop }
                let r = (dragOrigin ?? crop).rect(width: CGFloat(source.width), height: CGFloat(source.height))
                let span = charm == .locket ? max(design.aperture.width, design.aperture.height) * 2 : 115.6
                crop.x = min(1, max(0, (dragOrigin?.x ?? 0.5) - value.translation.width / span * r.width / CGFloat(source.width)))
                crop.y = min(1, max(0, (dragOrigin?.y ?? 0.5) - value.translation.height / span * r.height / CGFloat(source.height)))
                updatePreview()
            }.onEnded { _ in dragOrigin = nil })
    }
    private func updatePreview() { preview = source.map { PhotoImport.cropped($0, crop: crop) } }
    private var printPicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Your photos").font(.callout.weight(.medium))
                Spacer()
                Text("\(prints.count) of 7").font(.caption).foregroundStyle(.secondary)
            }
            HStack(spacing: 6) {
                ForEach(Array(prints.enumerated()), id: \.element.id) { index, draft in
                    Button { stashPrint(); loadPrint(index) } label: {
                        VStack(spacing: 3) {
                            if let image = draft.photo?.image ?? store.original(asset: draft.asset) {
                                Image(nsImage: PhotoImport.cropped(image, crop: index == selectedPrint ? crop : draft.crop))
                                    .resizable().scaledToFill().frame(width: 45, height: 43).clipped()
                            }
                            Text("\(index + 1)").font(.system(size: 9))
                        }
                        .padding(4).background(.background)
                        .overlay(RoundedRectangle(cornerRadius: 5).stroke(index == selectedPrint ? Color.accentColor : Color.primary.opacity(0.12), lineWidth: index == selectedPrint ? 2 : 1))
                    }.buttonStyle(.plain).accessibilityLabel("Photo \(index + 1)")
                        .accessibilityAddTraits(index == selectedPrint ? .isSelected : [])
                }
                if prints.count < 7 {
                    Button { choose(adding: true) } label: {
                        VStack(spacing: 5) { Image(systemName: "plus"); Text("Add").font(.caption) }
                            .frame(width: 49, height: 60)
                            .background(RoundedRectangle(cornerRadius: 5).stroke(Color.primary.opacity(0.18), style: StrokeStyle(lineWidth: 1, dash: [3])))
                    }.buttonStyle(.plain).accessibilityLabel("Add photos, up to seven")
                }
                Spacer(minLength: 0)
            }.disabled(loading)
            Text("Hang the next photo to cycle through them in this order.")
                .font(.caption).foregroundStyle(.secondary)
        }
    }
    private func stashPrint() {
        guard prints.indices.contains(selectedPrint) else { return }
        prints[selectedPrint].photo = prepared; prints[selectedPrint].crop = crop; prints[selectedPrint].note = note
    }
    private func loadPrint(_ index: Int) {
        selectedPrint = index; dragOrigin = nil; error = nil
        if prints.indices.contains(index) {
            let draft = prints[index]; prepared = draft.photo
            source = draft.photo?.image ?? store.original(asset: draft.asset); crop = draft.crop; note = draft.note
        } else { prepared = nil; source = nil; crop = PhotoCrop(); note = "" }
        updatePreview()
    }
    private func removePrint() {
        guard prints.indices.contains(selectedPrint) else { return }
        prints.remove(at: selectedPrint); loadPrint(max(0, min(selectedPrint, prints.count - 1)))
    }
    private func choose(adding: Bool = false) {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.jpeg, .png, .heic]
        let append = charm == .photoPrint && (adding || prints.isEmpty)
        panel.allowsMultipleSelection = append; panel.canChooseDirectories = false
        panel.prompt = append ? "Add photos" : "Choose photo"
        guard panel.runModal() == .OK, !panel.urls.isEmpty else { return }
        let urls = panel.urls
        guard !append || urls.count <= 7 - prints.count else { error = "You can add \(7 - prints.count) more photos."; return }
        stashPrint(); loading = true; error = nil
        Task {
            do {
                var imported: [PreparedPhoto] = []
                for url in urls {
                    let access = url.startAccessingSecurityScopedResource()
                    defer { if access { url.stopAccessingSecurityScopedResource() } }
                    imported.append(try await Task.detached(priority: .userInitiated) { try PhotoImport.read(url) }.value)
                }
                if append {
                    let next = prints.count
                    prints.append(contentsOf: imported.map { PhotoPrintDraft(photo: $0) }); loadPrint(next)
                } else if let result = imported.first {
                    prepared = result; source = result.image; crop = PhotoCrop(); updatePreview(); stashPrint()
                }
            } catch { self.error = error.localizedDescription }
            loading = false
        }
    }
}
