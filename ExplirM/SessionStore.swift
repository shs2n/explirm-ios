import Foundation

@MainActor
final class SessionStore: ObservableObject {
    @Published var user: User?
    @Published var token: String?
    @Published var favoriteIDs: Set<String> = []
    @Published var dislikeIDs: Set<String> = []
    @Published var favoriteTracks: [Track] = []
    @Published var dislikeTracks: [Track] = []
    @Published var playlists: [Playlist] = []
    @Published var historyIDs: [String] = []
    @Published var isBusy = false
    @Published var errorMessage: String?
    @Published var toast: String?

    private let defaults = UserDefaults.standard
    private var localFavorites: Set<String> = []
    private var localDislikes: Set<String> = []
    private var localPlaylists: [Playlist] = []
    private var localHistoryIDs: [String] = []
    private var toastTask: Task<Void, Never>?

    private let tokenKey = "explirm_token"
    private let userKey = "explirm_cached_user"
    private let favKey = "explirm_liked"
    private let dislikeKey = "explirm_disliked"
    private let playlistsKey = "explirm_local_playlists"
    private let historyKey = "explirm_local_history"

    init() {
        localFavorites = Set(defaults.stringArray(forKey: favKey) ?? [])
        localDislikes = Set(defaults.stringArray(forKey: dislikeKey) ?? [])
        localHistoryIDs = defaults.stringArray(forKey: historyKey) ?? []
        if let data = defaults.data(forKey: playlistsKey),
           let pls = try? JSONDecoder().decode([Playlist].self, from: data) {
            localPlaylists = pls
        }
        favoriteIDs = localFavorites
        dislikeIDs = localDislikes
        playlists = localPlaylists
        historyIDs = localHistoryIDs
        if let savedToken = defaults.string(forKey: tokenKey), !savedToken.isEmpty {
            token = savedToken
            APIClient.shared.token = savedToken
            if let data = defaults.data(forKey: userKey),
               let cached = try? JSONDecoder().decode(User.self, from: data) {
                user = cached
            }
        }
    }

    var isLoggedIn: Bool { token != nil }

    // MARK: - Сохранение локальных данных

    private func saveUser() {
        if let u = user, let d = try? JSONEncoder().encode(u) {
            defaults.set(d, forKey: userKey)
        } else {
            defaults.removeObject(forKey: userKey)
        }
    }

    private func saveLocalFavorites() { defaults.set(Array(localFavorites), forKey: favKey) }
    private func saveLocalDislikes() { defaults.set(Array(localDislikes), forKey: dislikeKey) }
    private func saveLocalHistory() { defaults.set(localHistoryIDs, forKey: historyKey) }

    private func saveLocalPlaylists() {
        if let d = try? JSONEncoder().encode(localPlaylists) {
            defaults.set(d, forKey: playlistsKey)
        }
    }

    private func reloadLocal() {
        favoriteIDs = localFavorites
        dislikeIDs = localDislikes
        playlists = localPlaylists
        historyIDs = localHistoryIDs
    }

    // MARK: - Уведомления

    func showToast(_ text: String) {
        toast = text
        toastTask?.cancel()
        toastTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 2_200_000_000)
            if Task.isCancelled { return }
            self?.toast = nil
        }
    }

    // MARK: - Загрузка при старте

    func bootstrap() async {
        guard let tok = token, !tok.isEmpty else {
            reloadLocal()
            return
        }
        APIClient.shared.token = tok
        do {
            let profile = try await APIClient.shared.accountProfile()
            user = profile
            saveUser()
            await refreshServerData()
        } catch let error as APIError {
            let msg = error.errorDescription ?? ""
            if msg.contains("Session") || msg.contains("No token") {
                await clearSession()
            } else {
                reloadLocal()
            }
        } catch {
            reloadLocal()
        }
    }

    private func refreshServerData() async {
        if let favs = try? await APIClient.shared.favorites() {
            favoriteTracks = favs
            favoriteIDs = Set(favs.map { $0.id })
        }
        if let dls = try? await APIClient.shared.dislikes() {
            dislikeTracks = dls
            dislikeIDs = Set(dls.map { $0.id })
        }
        if let pls = try? await APIClient.shared.playlists() {
            playlists = pls
        }
        if let his = try? await APIClient.shared.history() {
            historyIDs = his.map { $0.id }
        }
    }

    private func clearSession() async {
        token = nil
        user = nil
        APIClient.shared.token = nil
        defaults.removeObject(forKey: tokenKey)
        defaults.removeObject(forKey: userKey)
        reloadLocal()
    }

    // MARK: - Вход / регистрация / выход

    func login(login loginValue: String, password: String) async -> Bool {
        let loginText = loginValue.trimmingCharacters(in: .whitespacesAndNewlines)
        if loginText.isEmpty || password.isEmpty {
            errorMessage = "Заполните все поля"
            return false
        }
        isBusy = true
        errorMessage = nil
        defer { isBusy = false }
        do {
            let res = try await APIClient.shared.login(login: loginText, password: password)
            guard let newToken = res.token else {
                errorMessage = "Не удалось войти"
                return false
            }
            token = newToken
            APIClient.shared.token = newToken
            defaults.set(newToken, forKey: tokenKey)
            if let u = res.user {
                user = u
                saveUser()
            }
            await afterLogin()
            return true
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }

    func register(login loginValue: String, email: String, password: String, firstName: String, lastName: String) async -> Bool {
        let l = loginValue.trimmingCharacters(in: .whitespacesAndNewlines)
        let e = email.trimmingCharacters(in: .whitespacesAndNewlines)
        let fn = firstName.trimmingCharacters(in: .whitespacesAndNewlines)
        let ln = lastName.trimmingCharacters(in: .whitespacesAndNewlines)
        isBusy = true
        errorMessage = nil
        defer { isBusy = false }
        do {
            _ = try await APIClient.shared.register(login: l, email: e, password: password, firstName: fn, lastName: ln)
            return await login(login: l, password: password)
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }

    func registerOnly(login loginValue: String, email: String, password: String, firstName: String, lastName: String) async -> Bool {
        let l = loginValue.trimmingCharacters(in: .whitespacesAndNewlines)
        let e = email.trimmingCharacters(in: .whitespacesAndNewlines)
        let fn = firstName.trimmingCharacters(in: .whitespacesAndNewlines)
        let ln = lastName.trimmingCharacters(in: .whitespacesAndNewlines)
        isBusy = true
        errorMessage = nil
        defer { isBusy = false }
        do {
            _ = try await APIClient.shared.register(login: l, email: e, password: password, firstName: fn, lastName: ln)
            return true
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }

    private func afterLogin() async {
        // Переносим локальные избранные на сервер
        if !localFavorites.isEmpty {
            for id in localFavorites {
                _ = try? await APIClient.shared.favoriteAdd(id)
            }
            localFavorites = []
            saveLocalFavorites()
        }
        // Переносим локальные плейлисты
        if !localPlaylists.isEmpty {
            for pl in localPlaylists {
                if let created = try? await APIClient.shared.playlistCreate(name: pl.name), let newId = created.id {
                    for tid in pl.trackIDs {
                        _ = try? await APIClient.shared.playlistAdd(playlistId: newId, trackId: tid)
                    }
                }
            }
            localPlaylists = []
            saveLocalPlaylists()
        }
        // Переносим историю
        if !localHistoryIDs.isEmpty {
            for tid in localHistoryIDs.reversed() {
                _ = try? await APIClient.shared.historyAdd(tid)
            }
            localHistoryIDs = []
            saveLocalHistory()
        }
        await refreshServerData()
        if let profile = try? await APIClient.shared.accountProfile() {
            user = profile
            saveUser()
        }
        showToast("Вы вошли как \(user?.name ?? "")")
    }

    func logout() async {
        if token != nil {
            _ = try? await APIClient.shared.logout()
        }
        await clearSession()
        showToast("Вы вышли из аккаунта")
    }

    // MARK: - Профиль

    func updateProfile(email: String, firstName: String, lastName: String) async -> Bool {
        isBusy = true
        errorMessage = nil
        defer { isBusy = false }
        do {
            let u = try await APIClient.shared.accountUpdate(email: email, firstName: firstName, lastName: lastName)
            user = u
            saveUser()
            showToast("Профиль обновлён")
            return true
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }

    func changePassword(current: String, new: String) async -> Bool {
        isBusy = true
        errorMessage = nil
        defer { isBusy = false }
        do {
            _ = try await APIClient.shared.accountPassword(current: current, new: new)
            showToast("Пароль изменён")
            return true
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }

    // MARK: - Избранное

    func isFavorite(_ id: String) -> Bool { favoriteIDs.contains(id) }
    func isDisliked(_ id: String) -> Bool { dislikeIDs.contains(id) }

    func toggleFavorite(_ id: String, track: Track? = nil) async {
        if favoriteIDs.contains(id) {
            favoriteIDs.remove(id)
            favoriteTracks.removeAll { $0.id == id }
            if token != nil {
                _ = try? await APIClient.shared.favoriteRemove(id)
            } else {
                localFavorites.remove(id)
                saveLocalFavorites()
            }
            ActionLog.log("Избранное: удалено \(id)")
        } else {
            favoriteIDs.insert(id)
            if let t = track {
                favoriteTracks.removeAll { $0.id == id }
                favoriteTracks.insert(t, at: 0)
            }
            if token != nil {
                _ = try? await APIClient.shared.favoriteAdd(id)
            } else {
                localFavorites.insert(id)
                saveLocalFavorites()
            }
            ActionLog.log("Избранное: добавлено \(id)")
        }
    }

    // MARK: - Дизлайки

    func toggleDislike(_ id: String, track: Track? = nil) async {
        if dislikeIDs.contains(id) {
            dislikeIDs.remove(id)
            dislikeTracks.removeAll { $0.id == id }
            if token != nil {
                _ = try? await APIClient.shared.dislikeRemove(id)
            } else {
                localDislikes.remove(id)
                saveLocalDislikes()
            }
            ActionLog.log("Дизлайк: удалено \(id)")
        } else {
            dislikeIDs.insert(id)
            if let t = track {
                dislikeTracks.removeAll { $0.id == id }
                dislikeTracks.insert(t, at: 0)
            }
            if token != nil {
                _ = try? await APIClient.shared.dislikeAdd(id)
            } else {
                localDislikes.insert(id)
                saveLocalDislikes()
            }
            ActionLog.log("Дизлайк: добавлено \(id)")
        }
    }

    // MARK: - История

    func recordPlay(_ track: Track) async {
        historyIDs.removeAll { $0 == track.id }
        historyIDs.insert(track.id, at: 0)
        if historyIDs.count > 10 { historyIDs = Array(historyIDs.prefix(10)) }
        if token != nil {
            _ = try? await APIClient.shared.historyAdd(track.id)
        } else {
            localHistoryIDs = historyIDs
            saveLocalHistory()
        }
    }

    // MARK: - Плейлисты

    @discardableResult
    func createPlaylist(name: String) async -> Bool {
        let title = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else {
            errorMessage = "Название не может быть пустым"
            return false
        }
        if token != nil {
            do {
                let res = try await APIClient.shared.playlistCreate(name: title)
                if let newId = res.id {
                    playlists.insert(Playlist(id: newId, name: title, items: []), at: 0)
                    return true
                }
                errorMessage = "Не удалось создать плейлист"
                return false
            } catch {
                errorMessage = error.localizedDescription
                return false
            }
        } else {
            let newId = (localPlaylists.map { $0.id }.max() ?? 0) + 1
            let pl = Playlist(id: newId, name: title, items: [])
            localPlaylists.insert(pl, at: 0)
            playlists = localPlaylists
            saveLocalPlaylists()
            return true
        }
    }

    func deletePlaylist(id: Int) async {
        if token != nil {
            _ = try? await APIClient.shared.playlistDelete(playlistId: id)
            playlists.removeAll { $0.id == id }
        } else {
            localPlaylists.removeAll { $0.id == id }
            playlists = localPlaylists
            saveLocalPlaylists()
        }
    }

    func renamePlaylist(id: Int, name: String) async {
        let title = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return }
        if token != nil {
            _ = try? await APIClient.shared.playlistRename(playlistId: id, name: title)
        }
        if let idx = playlists.firstIndex(where: { $0.id == id }) {
            let old = playlists[idx]
            playlists[idx] = Playlist(id: old.id, name: title, items: old.items ?? [])
        }
        if token == nil {
            if let idx = localPlaylists.firstIndex(where: { $0.id == id }) {
                let old = localPlaylists[idx]
                localPlaylists[idx] = Playlist(id: old.id, name: title, items: old.items ?? [])
            }
            playlists = localPlaylists
            saveLocalPlaylists()
        }
    }

    func addToPlaylist(playlistId: Int, trackId: String) async {
        if token != nil {
            do {
                _ = try await APIClient.shared.playlistAdd(playlistId: playlistId, trackId: trackId)
            } catch {
                showToast(error.localizedDescription)
                return
            }
        }
        if let idx = playlists.firstIndex(where: { $0.id == playlistId }) {
            var items = playlists[idx].items ?? []
            if !items.contains(trackId) {
                items.append(trackId)
                playlists[idx] = Playlist(id: playlists[idx].id, name: playlists[idx].name, items: items)
            }
        }
        if token == nil {
            localPlaylists = playlists
            saveLocalPlaylists()
        }
        showToast("Добавлено в плейлист")
    }

    func removeFromPlaylist(playlistId: Int, trackId: String) async {
        if token != nil {
            _ = try? await APIClient.shared.playlistRemove(playlistId: playlistId, trackId: trackId)
        }
        if let idx = playlists.firstIndex(where: { $0.id == playlistId }) {
            var items = playlists[idx].items ?? []
            items.removeAll { $0 == trackId }
            playlists[idx] = Playlist(id: playlists[idx].id, name: playlists[idx].name, items: items)
        }
        if token == nil {
            localPlaylists = playlists
            saveLocalPlaylists()
        }
    }

    // MARK: - Полный сброс

    func resetAll() async {
        token = nil
        user = nil
        APIClient.shared.token = nil
        localFavorites = []
        localDislikes = []
        localPlaylists = []
        localHistoryIDs = []
        favoriteIDs = []
        dislikeIDs = []
        favoriteTracks = []
        dislikeTracks = []
        playlists = []
        historyIDs = []
        let d = UserDefaults.standard
        for key in d.dictionaryRepresentation().keys where key.hasPrefix("explirm_") || key.hasPrefix("st_") {
            d.removeObject(forKey: key)
        }
        showToast("Данные клиента сброшены")
    }

    // MARK: - Сброс локальных данных

    func resetLocalData() {
        localFavorites = []
        localDislikes = []
        localPlaylists = []
        localHistoryIDs = []
        saveLocalFavorites()
        saveLocalDislikes()
        saveLocalPlaylists()
        saveLocalHistory()
        defaults.removeObject(forKey: "explirm_search_history")
        if token == nil { reloadLocal() }
        showToast("Локальные данные сброшены")
    }
}
