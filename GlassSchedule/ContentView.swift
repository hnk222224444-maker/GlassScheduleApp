import ActivityKit
import PhotosUI
import SwiftUI
import WidgetKit

struct ContentView: View {
    @State private var schedule: ScheduleData = SharedStore.shared.loadSchedule()
    @State private var config: AppConfig = SharedStore.shared.loadConfig()
    @State private var bgImage: UIImage? = SharedStore.shared.loadBackgroundImage()

    @State private var selectedTab = 0
    @State private var isScanning = false
    @State private var scanMode = "schedule"
    @State private var showCamera = false
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var selectedBgPhotoItem: PhotosPickerItem?
    @State private var alertMessage: String?
    @State private var liveActivityActive = false

    var body: some View {
        TabView(selection: $selectedTab) {
            HomeOverviewTab(
                schedule: $schedule,
                config: $config,
                bgImage: $bgImage,
                isScanning: $isScanning,
                liveActivityActive: $liveActivityActive,
                onCameraScan: { mode in
                    scanMode = mode
                    showCamera = true
                },
                selectedPhotoItem: $selectedPhotoItem,
                onToggleLiveActivity: toggleLiveActivity
            )
            .tabItem { Label("Главная", systemImage: "sparkles.rectangle.stack.fill") }
            .tag(0)

            ScheduleEditorTab(schedule: $schedule, config: $config)
                .tabItem { Label("Расписание", systemImage: "calendar") }
                .tag(1)

            RoomsAndBellsTab(schedule: $schedule)
                .tabItem { Label("Кабинеты", systemImage: "door.left.hand.open") }
                .tag(2)

            DesignSettingsTab(
                schedule: $schedule,
                config: $config,
                bgImage: $bgImage,
                selectedBgPhotoItem: $selectedBgPhotoItem
            )
            .tabItem { Label("Настройки", systemImage: "gearshape.fill") }
            .tag(3)
        }
        .tint(config.accent.color)
        .onChange(of: schedule) { _, newVal in
            SharedStore.shared.saveSchedule(newVal)
            updateLiveActivityIfRunning()
        }
        .onChange(of: config) { _, newVal in
            SharedStore.shared.saveConfig(newVal)
            updateLiveActivityIfRunning()
        }
        .onChange(of: selectedPhotoItem) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self),
                   let img = UIImage(data: data) {
                    await runScan(image: img, mode: "schedule")
                }
                selectedPhotoItem = nil
            }
        }
        .onChange(of: selectedBgPhotoItem) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self),
                   let img = UIImage(data: data) {
                    let blurred = ImageBlur.createBlurredBackground(from: img)
                    SharedStore.shared.saveBackgroundImage(blurred)
                    await MainActor.run {
                        bgImage = blurred
                        config.style = .photo
                    }
                }
                selectedBgPhotoItem = nil
            }
        }
        .sheet(isPresented: $showCamera) {
            CameraPicker { img in
                Task { await runScan(image: img, mode: scanMode) }
            }
        }
        .alert("GlassSchedule", isPresented: Binding(
            get: { alertMessage != nil },
            set: { if !$0 { alertMessage = nil } }
        )) {
            Button("Ок", role: .cancel) {}
        } message: {
            Text(alertMessage ?? "")
        }
        .onAppear {
            liveActivityActive = !Activity<ScheduleActivityAttributes>.activities.isEmpty
        }
    }

    private func runScan(image: UIImage, mode: String) async {
        await MainActor.run { isScanning = true }
        defer { Task { @MainActor in isScanning = false } }

        do {
            let updated = try await GeminiScanner.scan(
                image: image,
                apiKey: config.apiKey,
                mode: mode,
                currentSchedule: schedule
            )
            await MainActor.run {
                schedule = updated
                let count = updated.days.values.reduce(0) { $0 + $1.count }
                alertMessage = "Готово! Распознано уроков: \(count). Виджет обновлён."
            }
        } catch {
            await MainActor.run {
                alertMessage = error.localizedDescription
            }
        }
    }

    private func toggleLiveActivity() {
        if !Activity<ScheduleActivityAttributes>.activities.isEmpty {
            Task {
                for act in Activity<ScheduleActivityAttributes>.activities {
                    await act.end(nil, dismissalPolicy: .immediate)
                }
                await MainActor.run { liveActivityActive = false }
            }
            return
        }

        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            alertMessage = "Включи Live Activities в Настройки → GlassSchedule."
            return
        }

        guard let state = ScheduleEngine.computeState(schedule: schedule, config: config) else {
            alertMessage = "Сначала добавь хотя бы один урок."
            return
        }

        let attr = ScheduleActivityAttributes(dayTitle: state.dateLabel)
        let contentState = ScheduleActivityAttributes.ContentState(
            header: state.header,
            subject: state.lesson.subject,
            room: state.lesson.room,
            timeDisplay: state.timeDisplay,
            targetDate: state.targetDate,
            nextSubject: state.upcoming.first?.subject ?? "",
            nextRoom: state.upcoming.first?.room ?? "",
            isBreak: state.isBreak,
            isSoon: state.isSoon,
            accentRaw: config.accent.rawValue
        )

        do {
            _ = try Activity.request(
                attributes: attr,
                content: .init(state: contentState, staleDate: nil),
                pushType: nil
            )
            liveActivityActive = true
        } catch {
            alertMessage = "Не удалось запустить Live Activity: \(error.localizedDescription)"
        }
    }

    private func updateLiveActivityIfRunning() {
        let acts = Activity<ScheduleActivityAttributes>.activities
        guard !acts.isEmpty,
              let state = ScheduleEngine.computeState(schedule: schedule, config: config) else { return }

        let contentState = ScheduleActivityAttributes.ContentState(
            header: state.header,
            subject: state.lesson.subject,
            room: state.lesson.room,
            timeDisplay: state.timeDisplay,
            targetDate: state.targetDate,
            nextSubject: state.upcoming.first?.subject ?? "",
            nextRoom: state.upcoming.first?.room ?? "",
            isBreak: state.isBreak,
            isSoon: state.isSoon,
            accentRaw: config.accent.rawValue
        )
        Task {
            for act in acts {
                await act.update(.init(state: contentState, staleDate: nil))
            }
        }
    }
}

// MARK: - Tab 1: Home / Preview / Scanner / AOD Live Activity

struct HomeOverviewTab: View {
    @Binding var schedule: ScheduleData
    @Binding var config: AppConfig
    @Binding var bgImage: UIImage?
    @Binding var isScanning: Bool
    @Binding var liveActivityActive: Bool
    var onCameraScan: (String) -> Void
    @Binding var selectedPhotoItem: PhotosPickerItem?
    var onToggleLiveActivity: () -> Void

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    // Предпросмотр виджета
                    WidgetPreviewCard(schedule: schedule, config: config, bgImage: bgImage)
                        .frame(height: 165)
                        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 24, style: .continuous)
                                .stroke(Color.white.opacity(0.18), lineWidth: 1)
                        )
                        .padding(.horizontal)

                    // Кнопка Always-On Display / Dynamic Island Live Activity
                    Button(action: onToggleLiveActivity) {
                        HStack {
                            Image(systemName: liveActivityActive ? "stop.circle.fill" : "iphone.gen3.radiowaves.left.and.right")
                            Text(liveActivityActive ? "Остановить экран блокировки (AOD)" : "Запустить на экране блокировки (AOD)")
                                .fontWeight(.semibold)
                        }
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(liveActivityActive ? Color.red.opacity(0.25) : config.accent.color.opacity(0.22))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14)
                                .stroke(liveActivityActive ? Color.red : config.accent.color, lineWidth: 1)
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal)

                    // Блок ИИ-сканирования
                    VStack(alignment: .leading, spacing: 10) {
                        Text("ИИ-сканер расписания")
                            .font(.headline)

                        if isScanning {
                            HStack(spacing: 10) {
                                ProgressView()
                                Text("Распознаю расписание по фото...")
                                    .foregroundStyle(.secondary)
                            }
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(Color.white.opacity(0.06))
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                        } else {
                            HStack(spacing: 10) {
                                Button {
                                    onCameraScan("schedule")
                                } label: {
                                    Label("Сфоткать", systemImage: "camera.fill")
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 12)
                                        .background(Color.white.opacity(0.1))
                                        .clipShape(RoundedRectangle(cornerRadius: 12))
                                }

                                PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                                    Label("Из галереи", systemImage: "photo.fill")
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 12)
                                        .background(Color.white.opacity(0.1))
                                        .clipShape(RoundedRectangle(cornerRadius: 12))
                                }
                            }
                            .foregroundStyle(.white)

                            Button {
                                onCameraScan("bells")
                            } label: {
                                Label("Сфоткать звонки отдельно", systemImage: "bell.badge.fill")
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 10)
                                    .background(Color.white.opacity(0.07))
                                    .clipShape(RoundedRectangle(cornerRadius: 12))
                            }
                            .foregroundStyle(.white.opacity(0.9))
                        }
                    }
                    .padding(.horizontal)

                    // Быстрый фильтр до 15:00
                    Toggle(isOn: $config.onlyBefore15) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Только уроки до 15:00")
                                .font(.subheadline.bold())
                            Text("Скрывает внеурочки после 15:00")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding()
                    .background(Color.white.opacity(0.06))
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                    .padding(.horizontal)
                }
                .padding(.vertical)
            }
            .navigationTitle("GlassSchedule")
        }
    }
}

// MARK: - Live Preview Card inside App

struct WidgetPreviewCard: View {
    let schedule: ScheduleData
    let config: AppConfig
    let bgImage: UIImage?

    var body: some View {
        let state = ScheduleEngine.computeState(schedule: schedule, config: config)
        let accent = config.accent.color
        let isWhite = config.accent == .white
        let glowR = config.glowLevel.radius
        let glowO = config.glowLevel.opacity

        ZStack {
            if config.style == .photo, let bg = bgImage {
                Image(uiImage: bg)
                    .resizable()
                    .scaledToFill()
            } else if config.style == .clear {
                LinearGradient(colors: [Color.white.opacity(0.18), Color.white.opacity(0.06)], startPoint: .topLeading, endPoint: .bottomTrailing)
            } else {
                LinearGradient(colors: [Color(hex: 0x24222E), Color(hex: 0x131219)], startPoint: .topLeading, endPoint: .bottomTrailing)
            }

            if let s = state {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(s.header)
                            .font(.system(size: 10.5, weight: .bold))
                            .foregroundStyle(isWhite ? .white.opacity(0.85) : accent)
                            .shadow(color: accent.opacity(glowO * 0.7), radius: glowR * 0.6)
                        Spacer()
                        Text(s.dateLabel)
                            .font(.system(size: 10.5, weight: .bold))
                            .foregroundStyle(.white.opacity(0.92))
                    }

                    HStack(alignment: .top, spacing: 10) {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(spacing: 8) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 10)
                                        .fill(accent.opacity(isWhite ? 0.16 : 0.2))
                                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(accent.opacity(0.7), lineWidth: 1))
                                    Image(systemName: ScheduleEngine.sfSymbol(for: s.lesson.subject))
                                        .font(.system(size: 18, weight: .semibold))
                                        .foregroundStyle(isWhite ? .white : accent)
                                }
                                .frame(width: 36, height: 36)

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(s.lesson.subject.uppercased())
                                        .font(.system(size: 13, weight: .heavy))
                                        .foregroundStyle(.white)
                                        .lineLimit(1)
                                        .shadow(color: accent.opacity(glowO * 0.7), radius: glowR)

                                    if !s.lesson.room.isEmpty {
                                        Text("каб. \(s.lesson.room)")
                                            .font(.system(size: 10, weight: .semibold))
                                            .foregroundStyle(.white)
                                            .padding(.horizontal, 7)
                                            .padding(.vertical, 2)
                                            .background(accent.opacity(0.22))
                                            .overlay(Capsule().stroke(accent.opacity(0.65), lineWidth: 0.8))
                                            .clipShape(Capsule())
                                    }
                                }
                            }

                            Text(s.timeDisplay)
                                .font(.system(size: 24, weight: .heavy))
                                .foregroundStyle(.white)
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                                .shadow(color: accent.opacity(glowO * 0.65), radius: glowR)

                            Text(s.fallbackSubtitle)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(isWhite ? .white.opacity(0.9) : accent)

                            Spacer(minLength: 0)

                            HStack(spacing: 5) {
                                ForEach(0..<min(s.totalCount, 10), id: \.self) { idx in
                                    Circle()
                                        .fill(idx == s.activeIndex ? accent : Color.white.opacity(idx < s.activeIndex ? 0.7 : 0.28))
                                        .frame(width: idx == s.activeIndex ? 8 : 6.5, height: idx == s.activeIndex ? 8 : 6.5)
                                }
                            }
                        }

                        Spacer(minLength: 0)

                        VStack(alignment: .leading, spacing: 5) {
                            Text("ПОТОМ")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(.white.opacity(0.85))

                            if s.upcoming.isEmpty {
                                Text("Это последний урок на сегодня")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(.white.opacity(0.85))
                            } else {
                                ForEach(Array(s.upcoming.prefix(3).enumerated()), id: \.offset) { idx, item in
                                    HStack(spacing: 5) {
                                        if idx == 0 {
                                            RoundedRectangle(cornerRadius: 1.5)
                                                .fill(accent)
                                                .frame(width: 3, height: 22)
                                        }
                                        VStack(alignment: .leading, spacing: 1) {
                                            Text(item.subject)
                                                .font(.system(size: idx == 0 ? 11 : 10.5, weight: idx == 0 ? .bold : .semibold))
                                                .foregroundStyle(.white)
                                                .lineLimit(1)
                                            Text(item.room.isEmpty ? item.start : "\(item.start) · каб. \(item.room)")
                                                .font(.system(size: 10, weight: .semibold))
                                                .foregroundStyle(idx == 0 ? (isWhite ? .white : accent) : .white.opacity(0.85))
                                                .lineLimit(1)
                                        }
                                    }
                                }
                            }
                            Spacer(minLength: 0)
                        }
                        .frame(width: 118, alignment: .leading)
                        .padding(9)
                        .background(Color.black.opacity(0.32))
                        .overlay(RoundedRectangle(cornerRadius: 14).stroke(accent.opacity(0.45), lineWidth: 1))
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                    }
                }
                .padding(14)
            }
        }
    }
}

// MARK: - Tab 2: Schedule Editor + Final Schedule View

struct ScheduleEditorTab: View {
    @Binding var schedule: ScheduleData
    @Binding var config: AppConfig
    @State private var selectedDay = 1
    @State private var editingLesson: Lesson?
    @State private var isNewLesson = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("День", selection: $selectedDay) {
                    ForEach(1...6, id: \.self) { day in
                        Text(ScheduleEngine.shortDays[day] ?? "").tag(day)
                    }
                }
                .pickerStyle(.segmented)
                .padding()

                List {
                    let lessons = ScheduleEngine.sortedLessons(in: schedule, day: selectedDay, onlyBefore15: config.onlyBefore15)
                    ForEach(lessons) { lesson in
                        Button {
                            isNewLesson = false
                            editingLesson = lesson
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(lesson.subject)
                                        .font(.headline)
                                        .foregroundStyle(.white)
                                    Text("\(lesson.start) – \(lesson.end)")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                if !lesson.room.isEmpty {
                                    Text("каб. \(lesson.room)")
                                        .font(.caption.bold())
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 4)
                                        .background(config.accent.color.opacity(0.2))
                                        .clipShape(Capsule())
                                }
                            }
                        }
                    }
                    .onDelete { offsets in
                        let key = String(selectedDay)
                        let sorted = ScheduleEngine.sortedLessons(in: schedule, day: selectedDay, onlyBefore15: config.onlyBefore15)
                        let idsToRemove = Set(offsets.map { sorted[$0].id })
                        schedule.days[key]?.removeAll { idsToRemove.contains($0.id) }
                    }
                }
            }
            .navigationTitle(config.onlyBefore15 ? "Расписание (до 15:00)" : "Итоговое расписание")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        let key = String(selectedDay)
                        let nextIdx = (schedule.days[key]?.count ?? 0)
                        let bell = nextIdx < schedule.bells.count ? schedule.bells[nextIdx] : BellSlot(start: "08:30", end: "09:15")
                        isNewLesson = true
                        editingLesson = Lesson(subject: "", room: "", start: bell.start, end: bell.end)
                    } label: {
                        Image(systemName: "plus.circle.fill")
                    }
                }
            }
            .sheet(item: $editingLesson) { lesson in
                LessonFormSheet(lesson: lesson, isNew: isNewLesson) { saved in
                    let key = String(selectedDay)
                    var list = schedule.days[key] ?? []
                    if let idx = list.firstIndex(where: { $0.id == saved.id }) {
                        list[idx] = saved
                    } else {
                        list.append(saved)
                    }
                    schedule.days[key] = list.sorted { (ScheduleEngine.toMinutes($0.start) ?? 0) < (ScheduleEngine.toMinutes($1.start) ?? 0) }
                }
            }
        }
    }
}

struct LessonFormSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State var lesson: Lesson
    let isNew: Bool
    var onSave: (Lesson) -> Void

    var body: some View {
        NavigationStack {
            Form {
                Section("Урок") {
                    TextField("Название предмета", text: $lesson.subject)
                    TextField("Кабинет (например, 401)", text: $lesson.room)
                }
                Section("Время (ЧЧ:ММ)") {
                    TextField("Начало (08:30)", text: $lesson.start)
                    TextField("Конец (09:15)", text: $lesson.end)
                }
            }
            .navigationTitle(isNew ? "Новый урок" : "Изменить урок")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Сохранить") {
                        var copy = lesson
                        copy.subject = copy.subject.trimmingCharacters(in: .whitespaces)
                        copy.room = copy.room.trimmingCharacters(in: .whitespaces)
                        if let s = ScheduleEngine.normalizeTime(copy.start) { copy.start = s }
                        if let e = ScheduleEngine.normalizeTime(copy.end) { copy.end = e }
                        if !copy.subject.isEmpty {
                            onSave(copy)
                        }
                        dismiss()
                    }
                }
            }
        }
    }
}

// MARK: - Tab 3: Fast Rooms by Subject & Bells Editor

struct RoomsAndBellsTab: View {
    @Binding var schedule: ScheduleData
    @State private var section = 0
    @State private var editingSubject: String?
    @State private var roomDraft = ""

    private var uniqueSubjects: [(String, String)] {
        var map: [String: String] = [:]
        for day in 1...6 {
            for l in schedule.days[String(day)] ?? [] {
                let name = l.subject.trimmingCharacters(in: .whitespaces)
                if name.isEmpty { continue }
                if map[name] == nil || (map[name]?.isEmpty == true && !l.room.isEmpty) {
                    map[name] = l.room
                }
            }
        }
        return map.sorted { $0.key.localizedCompare($1.key) == .orderedAscending }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("Раздел", selection: $section) {
                    Text("Кабинеты").tag(0)
                    Text("Звонки").tag(1)
                }
                .pickerStyle(.segmented)
                .padding()

                if section == 0 {
                    List {
                        ForEach(uniqueSubjects, id: \.0) { subj, room in
                            Button {
                                roomDraft = room
                                editingSubject = subj
                            } label: {
                                HStack {
                                    Text(subj).foregroundStyle(.white)
                                    Spacer()
                                    Text(room.isEmpty ? "не указан" : "каб. \(room)")
                                        .foregroundStyle(room.isEmpty ? .secondary : .primary)
                                }
                            }
                        }
                    }
                } else {
                    List {
                        ForEach(Array(schedule.bells.enumerated()), id: \.element.id) { idx, _ in
                            HStack {
                                Text("\(idx + 1)-й урок").font(.subheadline.bold())
                                Spacer()
                                TextField("08:30", text: $schedule.bells[idx].start)
                                    .frame(width: 58)
                                    .multilineTextAlignment(.center)
                                    .textFieldStyle(.roundedBorder)
                                Text("–")
                                TextField("09:15", text: $schedule.bells[idx].end)
                                    .frame(width: 58)
                                    .multilineTextAlignment(.center)
                                    .textFieldStyle(.roundedBorder)
                            }
                        }

                        Button("Применить звонки ко всем дням") {
                            for day in 1...6 {
                                let key = String(day)
                                guard var arr = schedule.days[key] else { continue }
                                for i in 0..<arr.count where i < schedule.bells.count {
                                    if let s = ScheduleEngine.normalizeTime(schedule.bells[i].start) {
                                        schedule.bells[i].start = s
                                        arr[i].start = s
                                    }
                                    if let e = ScheduleEngine.normalizeTime(schedule.bells[i].end) {
                                        schedule.bells[i].end = e
                                        arr[i].end = e
                                    }
                                }
                                schedule.days[key] = arr
                            }
                        }
                        .fontWeight(.semibold)
                    }
                }
            }
            .navigationTitle(section == 0 ? "Кабинеты" : "Звонки")
            .alert(editingSubject ?? "Кабинет", isPresented: Binding(
                get: { editingSubject != nil },
                set: { if !$0 { editingSubject = nil } }
            )) {
                TextField("Номер кабинета (например, 401)", text: $roomDraft)
                Button("Сохранить для всех") {
                    if let subj = editingSubject {
                        let cleanRoom = roomDraft.trimmingCharacters(in: .whitespaces)
                        for day in 1...6 {
                            let key = String(day)
                            guard var arr = schedule.days[key] else { continue }
                            for i in 0..<arr.count where arr[i].subject.trimmingCharacters(in: .whitespaces) == subj {
                                arr[i].room = cleanRoom
                            }
                            schedule.days[key] = arr
                        }
                    }
                    editingSubject = nil
                }
                Button("Отмена", role: .cancel) { editingSubject = nil }
            } message: {
                Text("Кабинет проставится у всех уроков этого предмета за всю неделю.")
            }
        }
    }
}

// MARK: - Tab 4: Settings, Profile Account, API Connection & Design

struct DesignSettingsTab: View {
    @Binding var schedule: ScheduleData
    @Binding var config: AppConfig
    @Binding var bgImage: UIImage?
    @Binding var selectedBgPhotoItem: PhotosPickerItem?

    @State private var apiStatus: String = ""
    @State private var isTestingApi = false
    @State private var showProfileSheet = false
    @State private var draftName = ""
    @State private var draftClass = ""
    @State private var showImportSheet = false
    @State private var importCodeDraft = ""
    @State private var shareFeedback: String?
    @State private var isCloudBusy = false

    var body: some View {
        NavigationStack {
            Form {
                // 1. Аккаунт ученика + Вход через Google (Supabase)
                Section("Аккаунт (по желанию)") {
                    HStack(spacing: 12) {
                        ZStack {
                            Circle()
                                .fill(config.accent.color.opacity(0.25))
                                .frame(width: 44, height: 44)
                            Text(config.userName.isEmpty ? "👤" : String(config.userName.prefix(1)).uppercased())
                                .font(.headline.bold())
                                .foregroundStyle(.white)
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            Text(config.userName.isEmpty ? (config.cloudEmail.isEmpty ? "Гость" : config.cloudEmail) : config.userName)
                                .font(.headline)
                            Text(config.cloudEmail.isEmpty
                                 ? (config.userClass.isEmpty ? "Профиль не настроен" : "Класс: \(config.userClass)")
                                 : "Google: \(config.cloudEmail)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button(config.userName.isEmpty ? "Профиль" : "Изм.") {
                            draftName = config.userName
                            draftClass = config.userClass
                            showProfileSheet = true
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }

                    if config.cloudEmail.isEmpty {
                        Button {
                            Task { await handleGoogleSignIn() }
                        } label: {
                            HStack {
                                if isCloudBusy {
                                    ProgressView()
                                } else {
                                    Image(systemName: "g.circle.fill")
                                }
                                Text("Войти через Google (облако)")
                                    .fontWeight(.semibold)
                            }
                        }
                        .disabled(isCloudBusy)
                    } else {
                        Button("Выйти из Google-аккаунта", role: .destructive) {
                            config.cloudEmail = ""
                            config.cloudAccessToken = ""
                        }
                    }
                }

                // 2. Обмен с друзьями (Виджет + Расписание: офлайн-код GLASS1 и облачный 6-значный код)
                Section("Поделиться виджетом и расписанием") {
                    if let fullCode = makeBundle(includeSchedule: true, includeDesign: true).encodeToShareCode() {
                        ShareLink(item: fullCode, subject: Text("Мой виджет и расписание GlassSchedule")) {
                            Label("Отправить всё (Дизайн + Расписание)", systemImage: "square.and.arrow.up.fill")
                        }
                    }

                    if let designCode = makeBundle(includeSchedule: false, includeDesign: true).encodeToShareCode() {
                        ShareLink(item: designCode, subject: Text("Мой дизайн виджета GlassSchedule")) {
                            Label("Отправить только дизайн виджета", systemImage: "paintbrush.pointed.fill")
                        }
                    }

                    Button {
                        Task { await handleCloudPublish() }
                    } label: {
                        Label("Получить короткий облачный код (6 символов)", systemImage: "icloud.and.arrow.up.fill")
                    }
                    .disabled(isCloudBusy)

                    Button {
                        importCodeDraft = ""
                        showImportSheet = true
                    } label: {
                        Label("Импортировать от друга (код GLASS1 или 6 символов)", systemImage: "square.and.arrow.down.fill")
                    }
                }

                // 3. Подключение API (Gemini)
                Section("Подключение ИИ (Gemini API)") {
                    SecureField("Вставь ключ AIza...", text: $config.apiKey)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()

                    HStack {
                        Button {
                            Task { await testApiKey() }
                        } label: {
                            if isTestingApi {
                                ProgressView()
                            } else {
                                Label("Проверить подключение", systemImage: "checkmark.shield.fill")
                            }
                        }
                        .disabled(config.apiKey.trimmingCharacters(in: .whitespaces).isEmpty || isTestingApi)

                        Spacer()
                        if !apiStatus.isEmpty {
                            Text(apiStatus)
                                .font(.caption.bold())
                                .foregroundStyle(apiStatus.contains("✅") ? .green : .orange)
                        }
                    }

                    Link(destination: URL(string: "https://aistudio.google.com/apikey")!) {
                        Label("Получить бесплатный ключ (AI Studio)", systemImage: "arrow.up.right.square")
                    }
                }

                // 4. Дизайн, Фон и Glow
                Section("Фон и дизайн виджета") {
                    Picker("Стиль фона", selection: $config.style) {
                        ForEach(WidgetStyleMode.allCases) { mode in
                            Text(mode.title).tag(mode)
                        }
                    }

                    PhotosPicker(selection: $selectedBgPhotoItem, matching: .images) {
                        Label("Выбрать своё размытое фото", systemImage: "photo.on.rectangle.angled")
                    }

                    if bgImage != nil {
                        Button("Удалить фоновое фото", role: .destructive) {
                            SharedStore.shared.deleteBackgroundImage()
                            bgImage = nil
                            if config.style == .photo { config.style = .dark }
                        }
                    }

                    Picker("Цвет подсветки", selection: $config.accent) {
                        ForEach(AccentPreset.allCases) { preset in
                            Text(preset.title).tag(preset)
                        }
                    }

                    Picker("Уровень Glow", selection: $config.glowLevel) {
                        ForEach(GlowLevel.allCases) { lvl in
                            Text(lvl.title).tag(lvl)
                        }
                    }
                    .pickerStyle(.segmented)
                }
            }
            .navigationTitle("Настройки")
            .sheet(isPresented: $showProfileSheet) {
                NavigationStack {
                    Form {
                        Section("Твой профиль") {
                            TextField("Имя (например, Макс)", text: $draftName)
                            TextField("Класс (например, 9Б)", text: $draftClass)
                        }
                    }
                    .navigationTitle("Профиль")
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Отмена") { showProfileSheet = false }
                        }
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Сохранить") {
                                config.userName = draftName.trimmingCharacters(in: .whitespaces)
                                config.userClass = draftClass.trimmingCharacters(in: .whitespaces)
                                showProfileSheet = false
                            }
                        }
                    }
                }
            }
            .sheet(isPresented: $showImportSheet) {
                NavigationStack {
                    Form {
                        Section("Вставь код от друга") {
                            TextField("GLASS1:... или 6-значный код (A7K9P2)", text: $importCodeDraft, axis: .vertical)
                                .lineLimit(3...6)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                        }
                    }
                    .navigationTitle("Импорт пресета")
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Отмена") { showImportSheet = false }
                        }
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Применить") {
                                let code = importCodeDraft
                                showImportSheet = false
                                Task { await handleImport(raw: code) }
                            }
                            .disabled(importCodeDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        }
                    }
                }
            }
            .alert("GlassSchedule", isPresented: Binding(
                get: { shareFeedback != nil },
                set: { if !$0 { shareFeedback = nil } }
            )) {
                Button("Ок", role: .cancel) {}
            } message: {
                Text(shareFeedback ?? "")
            }
        }
    }

    private func makeBundle(includeSchedule: Bool, includeDesign: Bool) -> SharePresetBundle {
        SharePresetBundle(
            author: config.userName.isEmpty ? "Друг" : config.userName,
            schedule: includeSchedule ? schedule : nil,
            style: includeDesign ? config.style : nil,
            accent: includeDesign ? config.accent : nil,
            glowLevel: includeDesign ? config.glowLevel : nil,
            onlyBefore15: includeDesign ? config.onlyBefore15 : nil
        )
    }

    private func applyBundle(_ bundle: SharePresetBundle) {
        if let sch = bundle.schedule { schedule = sch }
        if let st = bundle.style { config.style = st }
        if let ac = bundle.accent { config.accent = ac }
        if let gl = bundle.glowLevel { config.glowLevel = gl }
        if let b15 = bundle.onlyBefore15 { config.onlyBefore15 = b15 }
    }

    private func handleGoogleSignIn() async {
        await MainActor.run { isCloudBusy = true }
        defer { Task { @MainActor in isCloudBusy = false } }
        do {
            let res = try await SupabaseClient.signInWithGoogle()
            await MainActor.run {
                config.cloudEmail = res.email
                config.cloudAccessToken = res.accessToken
                shareFeedback = "Успешный вход через Google (\(res.email)) ✅"
            }
        } catch {
            await MainActor.run { shareFeedback = error.localizedDescription }
        }
    }

    private func handleCloudPublish() async {
        guard let code = makeBundle(includeSchedule: true, includeDesign: true).encodeToShareCode() else { return }
        await MainActor.run { isCloudBusy = true }
        defer { Task { @MainActor in isCloudBusy = false } }
        do {
            let shortCode = try await SupabaseClient.publishPreset(
                shareCode: code,
                author: config.userName,
                accessToken: config.cloudAccessToken
            )
            UIPasteboard.general.string = shortCode
            await MainActor.run {
                shareFeedback = "Облачный код создан и скопирован: \(shortCode)\n\nСкинь эти 6 символов другу — он введёт их в «Импортировать от друга»!"
            }
        } catch {
            await MainActor.run { shareFeedback = error.localizedDescription }
        }
    }

    private func handleImport(raw: String) async {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if let bundle = SharePresetBundle.decode(from: trimmed) {
            await MainActor.run {
                applyBundle(bundle)
                shareFeedback = "Пресет от «\(bundle.author)» применён! ✅"
            }
            return
        }

        // Если это 6-значный облачный код — пробуем загрузить из Supabase
        if trimmed.count <= 10 {
            do {
                let payload = try await SupabaseClient.fetchPreset(shortCode: trimmed)
                if let bundle = SharePresetBundle.decode(from: payload) {
                    await MainActor.run {
                        applyBundle(bundle)
                        shareFeedback = "Облачный пресет от «\(bundle.author)» загружен! ✅"
                    }
                    return
                }
            } catch {
                await MainActor.run { shareFeedback = error.localizedDescription }
                return
            }
        }

        await MainActor.run {
            shareFeedback = "Не удалось прочитать код. Проверь, что скопировал строку полностью."
        }
    }

    private func testApiKey() async {
        let key = config.apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { return }
        await MainActor.run {
            isTestingApi = true
            apiStatus = ""
        }
        defer { Task { @MainActor in isTestingApi = false } }

        guard let encoded = key.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models?key=\(encoded)") else {
            await MainActor.run { apiStatus = "Ошибка URL" }
            return
        }

        do {
            let (_, resp) = try await URLSession.shared.data(from: url)
            if let http = resp as? HTTPURLResponse, http.statusCode == 200 {
                await MainActor.run { apiStatus = "Подключено ✅" }
            } else {
                await MainActor.run { apiStatus = "Ключ неверный ❌" }
            }
        } catch {
            await MainActor.run { apiStatus = "Нет сети / нужен VPN" }
        }
    }
}

// MARK: - Native Camera Picker

struct CameraPicker: UIViewControllerRepresentable {
    var onImage: (UIImage) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = UIImagePickerController.isSourceTypeAvailable(.camera) ? .camera : .photoLibrary
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, UINavigationControllerDelegate, UIImagePickerControllerDelegate {
        let parent: CameraPicker
        init(_ parent: CameraPicker) { self.parent = parent }

        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let img = info[.originalImage] as? UIImage {
                parent.onImage(img)
            }
            parent.dismiss()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.dismiss()
        }
    }
}
