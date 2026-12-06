import CarPlay
import Flutter
import UIKit

final class CarPlaySceneDelegate: UIResponder, CPTemplateApplicationSceneDelegate {
    private var channel: FlutterMethodChannel?
    private weak var controller: CPInterfaceController?
    private let library = CPListTemplate(title: "Library", sections: [])
    private var songs: [[String: String]] = []
    private var libraryPage = 0
    private var presetPage = 0
    private var mix: [String: Any]?
    private weak var mixTemplate: CPListTemplate?
    private weak var presetsTemplate: CPListTemplate?
    private weak var levelTemplate: CPListTemplate?
    private var selectedStem: String?
    private var mixRequest = 0

    func templateApplicationScene(
        _ scene: CPTemplateApplicationScene,
        didConnect interfaceController: CPInterfaceController
    ) {
        guard let app = UIApplication.shared.delegate as? AppDelegate else { return }

        controller = interfaceController
        channel = app.carPlayChannel
        library.emptyViewTitleVariants = ["Loading library…"]
        interfaceController.setRootTemplate(library, animated: false, completion: nil)
        channel?.setMethodCallHandler { [weak self] call, reply in
            switch call.method {
            case "libraryChanged":
                self?.reloadLibrary()
            case "mixChanged":
                self?.reloadMix()
            default:
                reply(FlutterMethodNotImplemented)
                return
            }
            reply(nil)
        }
        reloadLibrary()
        reloadMix()
    }

    func templateApplicationScene(
        _ scene: CPTemplateApplicationScene,
        didDisconnectInterfaceController interfaceController: CPInterfaceController
    ) {
        channel?.setMethodCallHandler(nil)
        channel = nil
        controller = nil
        mix = nil
        mixTemplate = nil
        presetsTemplate = nil
        levelTemplate = nil
        selectedStem = nil
        CPNowPlayingTemplate.shared.updateNowPlayingButtons([])
    }

    private func reloadMix() {
        mixRequest += 1
        let request = mixRequest
        channel?.invokeMethod("getMix", arguments: nil) { [weak self] result in
            guard let self, self.controller != nil, self.mixRequest == request else { return }
            let hadMix = self.mix != nil
            self.mix = result as? [String: Any]
            if hadMix != (self.mix != nil) {
                self.updateNowPlayingButtons()
            }
            self.updateMixTemplates()
        }
    }

    private func updateNowPlayingButtons() {
        let nowPlaying = CPNowPlayingTemplate.shared
        guard mix != nil,
              let mixImage = UIImage(systemName: "slider.horizontal.3"),
              let karaokeImage = UIImage(systemName: "mic") else {
            nowPlaying.updateNowPlayingButtons([])
            return
        }
        mixImage.accessibilityLabel = "Mix"
        karaokeImage.accessibilityLabel = "Karaoke"
        let karaoke = CPNowPlayingImageButton(image: karaokeImage) { [weak self] _ in
            guard let self, let song = self.mix?["song"] as? String else { return }
            self.channel?.invokeMethod("applyMix", arguments: ["song": song, "preset": "karaoke"])
        }
        let settings = CPNowPlayingImageButton(image: mixImage) { [weak self] _ in
            self?.openMix()
        }
        nowPlaying.updateNowPlayingButtons([karaoke, settings])
    }

    private func openMix() {
        guard let controller, mix != nil else { return }
        let template = CPListTemplate(title: "Mix", sections: [])
        template.emptyViewTitleVariants = ["Select a song first"]
        mixTemplate = template
        updateMixTemplates()
        controller.pushTemplate(template, animated: true, completion: nil)
    }

    private func updateMixTemplates() {
        guard mixTemplate != nil || presetsTemplate != nil || levelTemplate != nil else { return }
        guard let mix, let song = mix["song"] as? String else {
            mixTemplate?.updateSections([])
            presetsTemplate?.updateSections([])
            levelTemplate?.updateSections([])
            return
        }
        let selectedPreset = mix["selectedPreset"] as? String
        let presets = mix["presets"] as? [[String: String]] ?? []
        let stems = mix["stems"] as? [[String: Any]] ?? []

        if let mixTemplate {
            let presetItem = CPListItem(
                text: "Presets",
                detailText: presets.first { $0["id"] == selectedPreset }?["name"] ?? "Custom"
            )
            presetItem.accessoryType = .disclosureIndicator
            presetItem.handler = { [weak self] _, completion in
                if let self, let controller = self.controller {
                    let template = CPListTemplate(title: "Presets", sections: [])
                    self.presetsTemplate = template
                    self.presetPage = 0
                    self.updateMixTemplates()
                    controller.pushTemplate(template, animated: true, completion: nil)
                }
                completion()
            }
            let stemItems = stems.compactMap { stem -> CPListItem? in
                guard let id = stem["id"] as? String, let name = stem["name"] as? String,
                      let percent = stem["percent"] as? Int else { return nil }
                let item = CPListItem(text: name, detailText: "\(percent)%")
                item.accessoryType = .disclosureIndicator
                item.handler = { [weak self] _, completion in
                    if let self, let controller = self.controller {
                        let template = CPListTemplate(title: name, sections: [])
                        self.selectedStem = id
                        self.levelTemplate = template
                        self.updateMixTemplates()
                        controller.pushTemplate(template, animated: true, completion: nil)
                    }
                    completion()
                }
                return item
            }
            mixTemplate.updateSections([CPListSection(items: [presetItem] + stemItems)])
        }

        if let presetsTemplate {
            showPage(
                in: presetsTemplate,
                count: presets.count,
                page: presetPage,
                label: "Presets",
                makeItem: { index in
                    let preset = presets[index]
                    guard let id = preset["id"], let name = preset["name"] else { return nil }
                    return actionItem(
                        title: name,
                        selected: id == selectedPreset,
                        method: "applyMix",
                        arguments: ["song": song, "preset": id]
                    )
                },
                changePage: { [weak self] page in
                    self?.presetPage = page
                    self?.updateMixTemplates()
                }
            )
        }

        if let levelTemplate {
            guard let id = selectedStem,
                  let stem = stems.first(where: { ($0["id"] as? String) == id }),
                  let current = stem["percent"] as? Int else {
                levelTemplate.updateSections([])
                return
            }
            let levels = (mix["steps"] as? [Int] ?? []).map { percent in
                actionItem(
                    title: "\(percent)%",
                    selected: percent == current,
                    method: "setMixLevel",
                    arguments: ["song": song, "stem": id, "percent": percent]
                )
            }
            levelTemplate.updateSections([
                CPListSection(items: levels, header: "Current level \(current)%", sectionIndexTitle: nil)
            ])
        }
    }

    private func actionItem(
        title: String,
        selected: Bool,
        method: String,
        arguments: [String: Any]
    ) -> CPListItem {
        let item = CPListItem(text: title, detailText: selected ? "Selected" : nil)
        item.handler = { [weak self] _, completion in
            guard let channel = self?.channel else {
                completion()
                return
            }
            channel.invokeMethod(method, arguments: arguments) { _ in completion() }
        }
        return item
    }

    private func reloadLibrary() {
        channel?.invokeMethod("getLibrary", arguments: nil) { [weak self] result in
            // On cold launch Flutter sends libraryChanged once it is ready.
            guard let self, self.controller != nil,
                  let songs = result as? [[String: String]] else { return }
            self.songs = songs
            self.libraryPage = 0
            self.library.emptyViewTitleVariants = ["No saved songs"]
            self.updateLibraryTemplate()
        }
    }

    private func updateLibraryTemplate() {
        showPage(
            in: library,
            count: songs.count,
            page: libraryPage,
            label: "Songs",
            makeItem: { songItem(songs[$0]) },
            changePage: { [weak self] page in
                self?.libraryPage = page
                self?.updateLibraryTemplate()
            }
        )
    }

    private func songItem(_ song: [String: String]) -> CPListItem? {
        guard let id = song["id"], let title = song["title"] else { return nil }
        let item = CPListItem(text: title, detailText: song["artist"])
        item.handler = { [weak self] _, completion in
            guard let channel = self?.channel else {
                completion()
                return
            }
            channel.invokeMethod("playSong", arguments: id) { [weak self] result in
                completion()
                let nowPlaying = CPNowPlayingTemplate.shared
                if result as? Bool == true, let controller = self?.controller,
                   controller.topTemplate !== nowPlaying {
                    controller.pushTemplate(nowPlaying, animated: true, completion: nil)
                }
            }
        }
        return item
    }

    private func showPage(
        in template: CPListTemplate,
        count: Int,
        page: Int,
        label: String,
        makeItem: (Int) -> CPListItem?,
        changePage: @escaping (Int) -> Void
    ) {
        let limit = CPListTemplate.maximumItemCount
        let pageSize = count <= limit ? max(1, limit) : max(1, limit - 2)
        let lastPage = max(0, count - 1) / pageSize
        let page = min(page, lastPage)
        let start = page * pageSize
        let end = min(start + pageSize, count)
        var items: [CPListItem] = []

        if page > 0 {
            items.append(pageButton(title: "Previous \(label)") { changePage(page - 1) })
        }
        items.append(contentsOf: (start..<end).compactMap(makeItem))
        if page < lastPage {
            items.append(pageButton(title: "More \(label)") { changePage(page + 1) })
        }
        template.updateSections(items.isEmpty ? [] : [CPListSection(items: items)])
    }

    private func pageButton(title: String, action: @escaping () -> Void) -> CPListItem {
        let item = CPListItem(text: title, detailText: nil)
        item.handler = { _, completion in
            action()
            completion()
        }
        return item
    }
}
