import SwiftUI
import EventKit
import EventKitUI
import AVFoundation
import Speech

// MARK: Calls list for a project

struct MeetingsView: View {
    let store: ProjectStore
    @State private var booking = false
    @State private var scheduling = false

    private var upcoming: [Meeting] { store.meetings.filter(\.isUpcoming).sorted { $0.startsAt < $1.startsAt } }
    private var past: [Meeting] { store.meetings.filter { !$0.isUpcoming && $0.status != "canceled" } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .firstTextBaseline) {
                    SectionTitle(upright: "Calls and", italic: "notes", size: 34)
                    InfoButton(topic: .calls)
                }
                Text(store.studio ? "Every call with this client, with recordings turned into notes." : "Book time with the studio. Notes from each call are saved here.")
                    .font(Theme.sans(14)).foregroundStyle(Theme.graphite)
                if store.studio {
                    Button { scheduling = true } label: { Label("Schedule a call", systemImage: "plus") }.buttonStyle(PrimaryButtonStyle())
                } else {
                    Button { booking = true } label: { Label("Book a call", systemImage: "calendar.badge.plus") }.buttonStyle(PrimaryButtonStyle())
                }
                if !upcoming.isEmpty {
                    Eyebrow(text: "Coming up")
                    ForEach(upcoming) { m in NavigationLink { MeetingDetailView(meeting: m, studio: store.studio, onChange: { await store.load() }) } label: { MeetingRow(meeting: m) }.buttonStyle(.plain) }
                }
                if !past.isEmpty {
                    Eyebrow(text: "Past calls")
                    ForEach(past) { m in NavigationLink { MeetingDetailView(meeting: m, studio: store.studio, onChange: { await store.load() }) } label: { MeetingRow(meeting: m) }.buttonStyle(.plain) }
                }
                if store.meetings.isEmpty { Text("No calls yet.").font(Theme.sans(14)).foregroundStyle(Theme.graphite) }
            }
            .padding(20)
        }
        .linenScreen()
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $booking) {
            BookCallView(projectId: store.project.id, requestId: nil) { await store.load(); store.notifyStudio("booked") }
        }
        .sheet(isPresented: $scheduling) { StudioScheduleSheet(store: store) }
        .onAppear { if Demo.screen == "book" && !store.studio { booking = true } }
    }
}

struct MeetingRow: View {
    let meeting: Meeting
    var showClient = false
    var body: some View {
        HStack(spacing: 14) {
            VStack(spacing: 0) {
                Text(meeting.startsAt.formatted(.dateTime.month(.abbreviated))).font(Theme.sans(11, weight: .semibold)).textCase(.uppercase)
                Text(meeting.startsAt.formatted(.dateTime.day())).font(Theme.serif(24))
            }
            .frame(width: 48, height: 52).background(Theme.linen, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            VStack(alignment: .leading, spacing: 3) {
                Text(showClient ? (meeting.clientName ?? meeting.clientEmail) : (meeting.topic ?? "Call with The Developist"))
                    .font(Theme.sans(15, weight: .semibold)).lineLimit(1)
                Text("\(meeting.startsAt.formatted(date: .omitted, time: .shortened)) · \(meeting.minutes) min · \(meeting.placeLabel)")
                    .font(Theme.sans(13)).foregroundStyle(Theme.graphite)
                HStack(spacing: 6) {
                    if meeting.status == "canceled" { Pill(text: "Canceled") }
                    if meeting.hasNotes { Pill(text: "Notes", symbol: "doc.text") }
                    if meeting.transcript != nil { Pill(text: "Transcript", symbol: "waveform") }
                }
            }
            Spacer()
        }
        .foregroundStyle(Theme.ink)
        .card()
    }
}

/// Shown in the project room when a call is booked.
struct NextCallCard: View {
    let meeting: Meeting
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: meeting.placeSymbol).font(.system(size: 18)).frame(width: 40, height: 40)
                .background(Theme.ink, in: RoundedRectangle(cornerRadius: 10, style: .continuous)).foregroundStyle(Theme.linen)
            VStack(alignment: .leading, spacing: 2) {
                Text("Call \(Day.label(meeting.startsAt)) at \(meeting.startsAt.formatted(date: .omitted, time: .shortened))").font(Theme.sans(15, weight: .semibold))
                Text("\(meeting.placeLabel)\(meeting.topic.map { " · \($0)" } ?? "")").font(Theme.sans(13)).foregroundStyle(Theme.graphite).lineLimit(1)
            }
            Spacer()
        }
        .card()
    }
}

// MARK: Booking (clients and leads)

struct BookCallView: View {
    let projectId: UUID?
    let requestId: UUID?
    var onBooked: () async -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var availability = Availability.standard
    @State private var busy: [(Date, Int)] = []
    @State private var day: Date?
    @State private var slot: Date?
    @State private var minutes = 30
    @State private var place = "facetime"
    @State private var topic = ""
    @State private var recordOK = true
    @State private var sending = false
    @State private var error: String?
    @State private var booked: Date?

    private var tz: TimeZone { TimeZone(identifier: availability.tz) ?? .current }

    /// Open slots, grouped by day.
    private var days: [(Date, [Date])] {
        var cal = Calendar(identifier: .gregorian); cal.timeZone = tz
        let earliest = Date().addingTimeInterval(Double(availability.leadHours) * 3600)
        let parts = { (s: String) -> (Int, Int) in let p = s.split(separator: ":").compactMap { Int($0) }; return (p.first ?? 10, p.count > 1 ? p[1] : 0) }
        let (sh, sm) = parts(availability.start), (eh, em) = parts(availability.end)
        var out: [(Date, [Date])] = []
        for offset in 0..<(availability.weeks * 7) {
            guard let d = cal.date(byAdding: .day, value: offset, to: cal.startOfDay(for: Date())) else { continue }
            guard availability.days.contains(cal.component(.weekday, from: d)) else { continue }
            guard let open = cal.date(bySettingHour: sh, minute: sm, second: 0, of: d),
                  let close = cal.date(bySettingHour: eh, minute: em, second: 0, of: d) else { continue }
            var slots: [Date] = []
            var t = open
            while t.addingTimeInterval(Double(minutes) * 60) <= close {
                let end = t.addingTimeInterval(Double(minutes) * 60)
                let clash = busy.contains { b in b.0 < end && b.0.addingTimeInterval(Double(b.1) * 60) > t }
                if t >= earliest && !clash { slots.append(t) }
                t = t.addingTimeInterval(Double(availability.slot) * 60)
            }
            if !slots.isEmpty { out.append((d, slots)) }
        }
        return out
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    SectionTitle(upright: "Book a", italic: "call", size: 34)
                    if let booked {
                        VStack(alignment: .leading, spacing: 10) {
                            Label("Booked for \(booked.formatted(.dateTime.weekday(.wide).month().day().hour().minute()))", systemImage: "checkmark.circle.fill")
                                .font(Theme.sans(16, weight: .semibold)).foregroundStyle(Theme.moss)
                            Text("You'll get a reminder an hour before.").font(Theme.sans(14)).foregroundStyle(Theme.graphite)
                            AddToCalendarButton(title: "Call with The Developist", start: booked, minutes: minutes, notes: topic)
                            Button("Done") { dismiss() }.buttonStyle(PrimaryButtonStyle())
                        }.card()
                    } else {
                        Picker("Length", selection: $minutes) { Text("15 min").tag(15); Text("30 min").tag(30); Text("45 min").tag(45); Text("60 min").tag(60) }
                            .pickerStyle(.segmented).onChange(of: minutes) { _, _ in slot = nil }
                        let list = days
                        if list.isEmpty {
                            Text("No open times right now. Send a message and we'll find one.").font(Theme.sans(14)).foregroundStyle(Theme.graphite)
                        } else {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 8) {
                                    ForEach(list, id: \.0) { d, _ in
                                        Button { day = d; slot = nil } label: {
                                            VStack(spacing: 2) {
                                                Text(d.formatted(.dateTime.weekday(.abbreviated))).font(Theme.sans(12, weight: .medium))
                                                Text(d.formatted(.dateTime.day())).font(Theme.serif(24))
                                                Text(d.formatted(.dateTime.month(.abbreviated))).font(Theme.sans(11))
                                            }
                                            .frame(width: 58, height: 76)
                                            .background((day ?? list[0].0) == d ? Theme.ink : Theme.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                                            .foregroundStyle((day ?? list[0].0) == d ? Theme.linen : Theme.ink)
                                            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Theme.hairline, lineWidth: 1))
                                        }.buttonStyle(.plain)
                                    }
                                }
                            }
                            let chosen = list.first { $0.0 == (day ?? list[0].0) }?.1 ?? []
                            FlowLayout {
                                ForEach(chosen, id: \.self) { t in
                                    Button { slot = t } label: { Pill(text: t.formatted(date: .omitted, time: .shortened), selected: slot == t) }.buttonStyle(.plain)
                                }
                            }
                            Text("Times are in your time zone (\(TimeZone.current.localizedName(for: .shortGeneric, locale: .current) ?? TimeZone.current.identifier)).")
                                .font(Theme.sans(12)).foregroundStyle(Theme.graphite)
                        }
                        VStack(alignment: .leading, spacing: 8) {
                            Text("How should we meet?").font(Theme.sans(13, weight: .medium)).foregroundStyle(Theme.graphite)
                            FlowLayout {
                                ForEach([("facetime", "FaceTime"), ("phone", "Phone"), ("meet", "Google Meet"), ("in_person", "In person")], id: \.0) { p in
                                    Button { place = p.0 } label: { Pill(text: p.1, selected: place == p.0) }.buttonStyle(.plain)
                                }
                            }
                        }
                        Field(label: "What would you like to cover?", text: $topic, prompt: "Designs, timeline, a new idea...", axis: .vertical)
                        Toggle(isOn: $recordOK) {
                            HStack(spacing: 2) {
                                Text("OK to record for notes").font(Theme.sans(15, weight: .medium))
                                InfoButton(topic: .recording)
                            }
                        }.card()
                        if let error { Text(error).font(Theme.sans(13)).foregroundStyle(Theme.clay) }
                        Button(sending ? "Booking..." : "Book \(slot.map { $0.formatted(.dateTime.weekday(.abbreviated).hour().minute()) } ?? "a time")") {
                            Task { await book() }
                        }
                        .buttonStyle(PrimaryButtonStyle()).disabled(slot == nil || sending)
                    }
                }
                .padding(20)
            }
            .linenScreen()
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } } }
            .task { await load() }
        }
    }

    private func load() async {
        if let s: [StudioSettings] = try? await API.shared.select("developist_settings", ["id": "eq.1"]), let a = s.first?.availability { availability = a }
        struct Busy: Decodable { let startsAt: Date; let minutes: Int }
        let from = API.iso(Date()), to = API.iso(Date().addingTimeInterval(Double(availability.weeks * 7 + 1) * 86_400))
        if let b: [Busy] = try? await API.shared.rpc("developist_busy", ["from_ts": from, "to_ts": to]) {
            busy = b.map { ($0.startsAt, $0.minutes) }
        }
    }

    private func book() async {
        guard let slot else { return }
        sending = true; error = nil; defer { sending = false }
        do {
            let _: String = try await API.shared.rpc("developist_book_call", [
                "p": projectId?.uuidString.lowercased() ?? NSNull(), "r": requestId?.uuidString.lowercased() ?? NSNull(),
                "starts": API.iso(slot), "mins": minutes, "t": topic, "pl": place, "rec": recordOK])
            booked = slot
            await onBooked()
        } catch { self.error = error.localizedDescription; await load() }
    }
}

/// Studio: put a call on the calendar for this client directly.
struct StudioScheduleSheet: View {
    let store: ProjectStore
    @Environment(\.dismiss) private var dismiss
    @State private var when = Calendar.current.date(byAdding: .day, value: 1, to: Date()) ?? Date()
    @State private var minutes = 30
    @State private var place = "facetime"
    @State private var topic = ""
    @State private var link = ""
    @State private var error: String?

    var body: some View {
        NavigationStack {
            Form {
                DatePicker("When", selection: $when)
                Picker("Length", selection: $minutes) { Text("15 min").tag(15); Text("30 min").tag(30); Text("45 min").tag(45); Text("60 min").tag(60) }
                Picker("How", selection: $place) { Text("FaceTime").tag("facetime"); Text("Phone").tag("phone"); Text("Google Meet").tag("meet"); Text("In person").tag("in_person") }
                TextField("Topic", text: $topic)
                if place == "meet" { TextField("Meet link (https://meet.google.com/...)", text: $link).keyboardType(.URL).textInputAutocapitalization(.never) }
                if let error { Text(error).foregroundStyle(Theme.clay) }
            }
            .navigationTitle("Schedule a call").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save") { Task { await save() } } }
            }
        }
    }

    private func save() async {
        do {
            try await API.shared.insertMany("developist_meetings", [[
                "project_id": store.project.id.uuidString.lowercased(), "client_email": store.project.clientEmail.lowercased(),
                "client_name": store.project.clientName, "starts_at": API.iso(when), "minutes": minutes, "place": place,
                "topic": topic.trimmed.isEmpty ? NSNull() : topic.trimmed, "link": link.trimmed.hasPrefix("https://") ? link.trimmed : NSNull()]])
            store.notifyClient("call", when.formatted(.dateTime.weekday(.wide).month().day().hour().minute()))
            await store.load()
            dismiss()
        } catch { self.error = error.localizedDescription }
    }
}

// MARK: One call

struct MeetingDetailView: View {
    @State var meeting: Meeting
    let studio: Bool
    var onChange: () async -> Void
    @State private var recording = false
    @State private var editing = false
    @State private var error: String?
    @State private var showTranscript = false

    private var showNotes: Bool { studio || meeting.sharedAt != nil }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 6) {
                    Eyebrow(text: meeting.status == "canceled" ? "Canceled" : meeting.isUpcoming ? "Coming up" : "Past call")
                    SectionTitle(upright: "", italic: meeting.topic ?? "Call", size: 32)
                    Text("\(meeting.startsAt.formatted(.dateTime.weekday(.wide).month().day().hour().minute())) · \(meeting.minutes) min · \(meeting.placeLabel)")
                        .font(Theme.sans(14)).foregroundStyle(Theme.graphite)
                    if studio { Text(meeting.clientName.map { "\($0) · \(meeting.clientEmail)" } ?? meeting.clientEmail).font(Theme.sans(13)).foregroundStyle(Theme.graphite) }
                    Label(meeting.recordOk ? "OK to record" : "Don't record", systemImage: meeting.recordOk ? "record.circle" : "mic.slash")
                        .font(Theme.sans(13, weight: .medium)).foregroundStyle(meeting.recordOk ? Theme.moss : Theme.graphite)
                }
                if meeting.isUpcoming {
                    if let l = meeting.link, let url = URL(string: l) { Link(destination: url) { Text("Join Google Meet") }.buttonStyle(PrimaryButtonStyle()) }
                    AddToCalendarButton(title: studio ? "Call with \(meeting.clientName ?? meeting.clientEmail)" : "Call with The Developist",
                                        start: meeting.startsAt, minutes: meeting.minutes, notes: meeting.topic ?? "")
                    if !studio {
                        Button("Cancel this call") { Task { await cancel() } }
                            .font(Theme.sans(14, weight: .medium)).foregroundStyle(Theme.clay).frame(maxWidth: .infinity)
                    }
                }
                if studio && meeting.status != "canceled" {
                    Button { recording = true } label: { Label(meeting.transcript == nil ? "Record this call" : "Record again", systemImage: "record.circle") }
                        .buttonStyle(PrimaryButtonStyle(color: Theme.clay))
                    Button { editing = true } label: { Label(meeting.hasNotes ? "Edit notes" : "Write notes", systemImage: "square.and.pencil") }
                        .buttonStyle(SecondaryButtonStyle())
                }
                if showNotes && meeting.hasNotes {
                    notesBlock("Summary", meeting.summary)
                    notesBlock("Decisions", meeting.decisions)
                    notesBlock("To-dos", meeting.actions)
                    notesBlock("Notes", meeting.notes)
                    if studio {
                        if let at = meeting.sharedAt {
                            Label("Shared with the client \(Fmt.day(at))", systemImage: "person.2").font(Theme.sans(13)).foregroundStyle(Theme.moss)
                        } else {
                            Button("Share notes with the client") { Task { await share() } }.buttonStyle(PrimaryButtonStyle())
                        }
                    }
                } else if !studio && !meeting.isUpcoming && meeting.status != "canceled" {
                    Text("Notes from this call will show up here once they're ready.").font(Theme.sans(14)).foregroundStyle(Theme.graphite)
                }
                if let t = meeting.transcript, showNotes {
                    DisclosureGroup("Full transcript", isExpanded: $showTranscript) {
                        Text(t).font(Theme.sans(13)).textSelection(.enabled).padding(.top, 8)
                    }
                    .font(Theme.sans(14, weight: .medium)).tint(Theme.ink).card()
                }
                if let error { Text(error).font(Theme.sans(13)).foregroundStyle(Theme.clay) }
            }
            .padding(20)
        }
        .linenScreen()
        .navigationBarTitleDisplayMode(.inline)
        .fullScreenCover(isPresented: $recording) {
            RecordMeetingView(meeting: meeting) { updated in meeting = updated; Task { await onChange() } }
        }
        .sheet(isPresented: $editing) {
            MeetingNotesEditor(meeting: meeting) { updated in meeting = updated; Task { await onChange() } }
        }
    }

    @ViewBuilder private func notesBlock(_ title: String, _ text: String?) -> some View {
        if let text, !text.trimmed.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                Eyebrow(text: title)
                BulletText(text: text)
            }.card()
        }
    }

    private func cancel() async {
        do { try await API.shared.rpcVoid("developist_cancel_call", ["m": meeting.id.uuidString.lowercased()]); meeting.status = "canceled"; await onChange() }
        catch { self.error = error.localizedDescription }
    }

    private func share() async {
        do {
            try await API.shared.update("developist_meetings", id: meeting.id, ["shared_at": API.iso(Date()), "status": "done"])
            meeting.sharedAt = Date(); meeting.status = "done"
            if let pid = meeting.projectId {
                _ = try? await API.shared.function("developist-request", ["action": "tell", "project_id": pid.uuidString.lowercased(), "event": "notes", "detail": meeting.topic ?? "your call"], auth: true)
            }
            await onChange()
        } catch { self.error = error.localizedDescription }
    }
}

struct MeetingNotesEditor: View {
    let meeting: Meeting
    var onSave: (Meeting) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var summary = ""
    @State private var decisions = ""
    @State private var actions = ""
    @State private var notes = ""
    @State private var error: String?

    var body: some View {
        NavigationStack {
            Form {
                Section("Summary") { TextField("", text: $summary, axis: .vertical).lineLimit(3...10) }
                Section("Decisions") { TextField("", text: $decisions, axis: .vertical).lineLimit(2...10) }
                Section("To-dos") { TextField("", text: $actions, axis: .vertical).lineLimit(2...10) }
                Section { TextField("", text: $notes, axis: .vertical).lineLimit(3...20) } header: { Text("Notes") } footer: {
                    Text("The client sees these once you tap Share.")
                }
                if let error { Text(error).foregroundStyle(Theme.clay) }
            }
            .font(Theme.sans(15))
            .navigationTitle("Call notes").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save") { Task { await save() } } }
            }
            .onAppear { summary = meeting.summary ?? ""; decisions = meeting.decisions ?? ""; actions = meeting.actions ?? ""; notes = meeting.notes ?? "" }
        }
    }

    private func save() async {
        func opt(_ s: String) -> Any { s.trimmed.isEmpty ? NSNull() : s.trimmed }
        do {
            try await API.shared.update("developist_meetings", id: meeting.id, ["summary": opt(summary), "decisions": opt(decisions), "actions": opt(actions), "notes": opt(notes)])
            var m = meeting; m.summary = summary.trimmed; m.decisions = decisions.trimmed; m.actions = actions.trimmed; m.notes = notes.trimmed
            onSave(m); dismiss()
        } catch { self.error = error.localizedDescription }
    }
}

// MARK: Recording (studio only)

/// Records the room through the phone's microphone, transcribes on the phone, then asks Claude for a summary.
/// Audio never leaves the phone and is deleted after transcription; only the text is saved.
struct RecordMeetingView: View {
    let meeting: Meeting
    var onDone: (Meeting) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var consent = false
    @State private var recorder: AVAudioRecorder?
    @State private var startedAt: Date?
    @State private var phase = Phase.ready
    @State private var error: String?
    @State private var level: Float = 0
    private let timer = Timer.publish(every: 0.2, on: .main, in: .common).autoconnect()

    enum Phase { case ready, recording, transcribing, summarizing, done }

    private var fileURL: URL { FileManager.default.temporaryDirectory.appendingPathComponent("developist-call-\(meeting.id.uuidString).m4a") }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 18) {
                SectionTitle(upright: "Record", italic: meeting.clientName ?? "this call", size: 32)
                switch phase {
                case .ready:
                    VStack(alignment: .leading, spacing: 10) {
                        Eyebrow(text: "Before you start, say:")
                        Text("“I'd like to record this call so I can send you accurate notes. Is that OK with everyone?”")
                            .font(Theme.serif(22, italic: true))
                        Text("Ohio needs one person's consent, but some states (like California, Florida, and Illinois) need everyone's, so always ask.")
                            .font(Theme.sans(13)).foregroundStyle(Theme.graphite)
                        if !meeting.recordOk {
                            Label("They said not to record when they booked. Ask again before you start.", systemImage: "exclamationmark.triangle")
                                .font(Theme.sans(13, weight: .medium)).foregroundStyle(Theme.clay)
                        }
                    }.card()
                    Toggle("Everyone on the call said yes", isOn: $consent).font(Theme.sans(15, weight: .medium)).card()
                    Text("For FaceTime or phone calls, put the call on speaker. iPhone apps can't record a call directly.")
                        .font(Theme.sans(13)).foregroundStyle(Theme.graphite)
                    Spacer()
                    Button("Start recording") { Task { await start() } }.buttonStyle(PrimaryButtonStyle(color: Theme.clay)).disabled(!consent)
                case .recording:
                    Spacer()
                    VStack(spacing: 16) {
                        Circle().fill(Theme.clay).frame(width: 90 + CGFloat(level) * 60, height: 90 + CGFloat(level) * 60)
                            .overlay(Image(systemName: "waveform").font(.system(size: 34)).foregroundStyle(Theme.linen))
                            .animation(.easeOut(duration: 0.2), value: level)
                        Text(elapsed).font(Theme.serif(44)).monospacedDigit()
                        Text("Recording. Keep the app open.").font(Theme.sans(14)).foregroundStyle(Theme.graphite)
                    }.frame(maxWidth: .infinity)
                    Spacer()
                    Button("Stop and make notes") { Task { await stop() } }.buttonStyle(PrimaryButtonStyle())
                case .transcribing, .summarizing:
                    Spacer()
                    VStack(spacing: 12) {
                        ProgressView().controlSize(.large)
                        Text(phase == .transcribing ? "Turning the recording into text on your phone..." : "Claude is writing the summary...")
                            .font(Theme.sans(15)).multilineTextAlignment(.center)
                    }.frame(maxWidth: .infinity)
                    Spacer()
                case .done:
                    Label("Notes saved. Review them, then share with the client.", systemImage: "checkmark.circle.fill")
                        .font(Theme.sans(16, weight: .semibold)).foregroundStyle(Theme.moss)
                    Spacer()
                    Button("Done") { dismiss() }.buttonStyle(PrimaryButtonStyle())
                }
                if let error { Text(error).font(Theme.sans(13)).foregroundStyle(Theme.clay) }
            }
            .padding(20)
            .linenScreen()
            .toolbar {
                if phase == .ready { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
            }
            .onReceive(timer) { _ in
                guard let r = recorder, r.isRecording else { return }
                r.updateMeters()
                level = max(0, min(1, (r.averagePower(forChannel: 0) + 50) / 50))
            }
            .interactiveDismissDisabled(phase != .ready && phase != .done)
        }
    }

    private var elapsed: String {
        guard let s = startedAt else { return "0:00" }
        let t = Int(Date().timeIntervalSince(s)); return String(format: "%d:%02d", t / 60, t % 60)
    }

    private func start() async {
        error = nil
        guard await AVAudioApplication.requestRecordPermission() else { error = "Allow the microphone in Settings to record."; return }
        let speech = await withCheckedContinuation { c in SFSpeechRecognizer.requestAuthorization { c.resume(returning: $0) } }
        guard speech == .authorized else { error = "Allow speech recognition in Settings so the app can write the transcript."; return }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .allowBluetooth])
            try session.setActive(true)
            let r = try AVAudioRecorder(url: fileURL, settings: [AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 16_000,
                                                                AVNumberOfChannelsKey: 1, AVEncoderAudioQualityKey: AVAudioQuality.medium.rawValue])
            r.isMeteringEnabled = true
            guard r.record() else { error = "Couldn't start recording."; return }
            recorder = r; startedAt = Date(); phase = .recording
            UIApplication.shared.isIdleTimerDisabled = true
            _ = try? await API.shared.update("developist_meetings", id: meeting.id, ["consent_at": API.iso(Date())])
        } catch { self.error = error.localizedDescription }
    }

    private func stop() async {
        recorder?.stop(); recorder = nil
        UIApplication.shared.isIdleTimerDisabled = false
        try? AVAudioSession.sharedInstance().setActive(false)
        phase = .transcribing
        do {
            let text = try await transcribe(fileURL)
            try? FileManager.default.removeItem(at: fileURL)
            var m = meeting
            m.transcript = text
            try await API.shared.update("developist_meetings", id: meeting.id, ["transcript": text, "status": "done"])
            phase = .summarizing
            if let s = try? await summarize(text) {
                m.summary = s.summary; m.decisions = s.decisions; m.actions = s.actions
                try await API.shared.update("developist_meetings", id: meeting.id, ["summary": s.summary, "decisions": s.decisions, "actions": s.actions])
            } else {
                error = "The transcript is saved, but the summary didn't come back. You can write notes yourself."
            }
            m.status = "done"
            onDone(m)
            phase = .done
        } catch {
            self.error = error.localizedDescription
            phase = .done
        }
    }

    private func transcribe(_ url: URL) async throws -> String {
        guard let rec = SFSpeechRecognizer(locale: Locale(identifier: "en-US")), rec.isAvailable else {
            throw APIError(message: "Speech recognition isn't available right now.")
        }
        let req = SFSpeechURLRecognitionRequest(url: url)
        if rec.supportsOnDeviceRecognition { req.requiresOnDeviceRecognition = true }
        req.addsPunctuation = true
        req.shouldReportPartialResults = false
        return try await withCheckedThrowingContinuation { c in
            var finished = false
            rec.recognitionTask(with: req) { result, err in
                if finished { return }
                if let result, result.isFinal { finished = true; c.resume(returning: result.bestTranscription.formattedString) }
                else if let err { finished = true; c.resume(throwing: err) }
            }
        }
    }

    struct Summary: Decodable { let summary: String; let decisions: String; let actions: String }

    private func summarize(_ transcript: String) async throws -> Summary {
        let data = try await API.shared.function("developist-request", [
            "action": "summarize", "meeting_id": meeting.id.uuidString.lowercased(), "transcript": String(transcript.prefix(150_000))], auth: true)
        return try JSONDecoder().decode(Summary.self, from: data)
    }
}

// MARK: Calendar

struct AddToCalendarButton: View {
    let title: String
    let start: Date
    let minutes: Int
    let notes: String
    @State private var open = false

    var body: some View {
        Button { open = true } label: { Label("Add to my calendar", systemImage: "calendar.badge.plus") }
            .buttonStyle(SecondaryButtonStyle())
            .sheet(isPresented: $open) {
                CalendarEventSheet(title: title, start: start, minutes: minutes, notes: notes).ignoresSafeArea()
            }
    }
}

/// Apple's own "add event" screen. On iOS 17 it needs no calendar permission.
struct CalendarEventSheet: UIViewControllerRepresentable {
    let title: String
    let start: Date
    let minutes: Int
    let notes: String

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIViewController(context: Context) -> EKEventEditViewController {
        let store = EKEventStore()
        let event = EKEvent(eventStore: store)
        event.title = title
        event.startDate = start
        event.endDate = start.addingTimeInterval(Double(minutes) * 60)
        event.notes = notes.isEmpty ? nil : notes
        event.addAlarm(EKAlarm(relativeOffset: -3600))
        let vc = EKEventEditViewController()
        vc.eventStore = store
        vc.event = event
        vc.editViewDelegate = context.coordinator
        return vc
    }

    func updateUIViewController(_ vc: EKEventEditViewController, context: Context) {}

    final class Coordinator: NSObject, EKEventEditViewDelegate {
        func eventEditViewController(_ controller: EKEventEditViewController, didCompleteWith action: EKEventEditViewAction) {
            controller.dismiss(animated: true)
        }
    }
}

// MARK: Studio availability

struct AvailabilityView: View {
    @State private var a = Availability.standard
    @State private var startTime = Date()
    @State private var endTime = Date()
    @State private var message: String?

    var body: some View {
        Form {
            Section("Days clients can book") {
                ForEach(1...7, id: \.self) { d in
                    Toggle(Calendar.current.weekdaySymbols[d - 1], isOn: Binding(
                        get: { a.days.contains(d) },
                        set: { on in if on { a.days.append(d); a.days.sort() } else { a.days.removeAll { $0 == d } } }))
                }
            }
            Section("Hours (\(a.tz))") {
                DatePicker("From", selection: $startTime, displayedComponents: .hourAndMinute)
                DatePicker("To", selection: $endTime, displayedComponents: .hourAndMinute)
                Stepper("Start a call every \(a.slot) min", value: $a.slot, in: 15...60, step: 15)
            }
            Section {
                Stepper("At least \(a.leadHours) hours' notice", value: $a.leadHours, in: 2...96, step: 2)
                Stepper("Up to \(a.weeks) week\(a.weeks == 1 ? "" : "s") ahead", value: $a.weeks, in: 1...8)
                Button("Use my time zone (\(TimeZone.current.identifier))") { a.tz = TimeZone.current.identifier }
            }
            if let message { Text(message).foregroundStyle(Theme.graphite) }
        }
        .font(Theme.sans(15))
        .navigationTitle("When clients can book").navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Save") { Task { await save() } } } }
        .task { await load() }
    }

    private func clock(_ s: String) -> Date {
        var cal = Calendar.current; cal.timeZone = TimeZone(identifier: a.tz) ?? .current
        let p = s.split(separator: ":").compactMap { Int($0) }
        return cal.date(bySettingHour: p.first ?? 10, minute: p.count > 1 ? p[1] : 0, second: 0, of: Date()) ?? Date()
    }
    private func hhmm(_ d: Date) -> String {
        var cal = Calendar.current; cal.timeZone = TimeZone(identifier: a.tz) ?? .current
        let c = cal.dateComponents([.hour, .minute], from: d)
        return String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0)
    }

    private func load() async {
        if let s: [StudioSettings] = try? await API.shared.select("developist_settings", ["id": "eq.1"]), let v = s.first?.availability { a = v }
        startTime = clock(a.start); endTime = clock(a.end)
    }

    private func save() async {
        a.start = hhmm(startTime); a.end = hhmm(endTime)
        let dict: [String: Any] = ["days": a.days, "start": a.start, "end": a.end, "slot": a.slot, "tz": a.tz, "lead_hours": a.leadHours, "weeks": a.weeks]
        do {
            try await API.shared.updateWhere("developist_settings", ["id": "eq.1"], ["availability": dict, "updated_at": API.iso(Date())])
            message = "Saved."
        } catch { message = error.localizedDescription }
    }
}


/// Text where lines starting with "• " or "- " become bullets with a hanging indent.
struct BulletText: View {
    let text: String
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(Array(text.components(separatedBy: "\n").enumerated()), id: \.offset) { _, raw in
                let line = raw.trimmed
                if line.hasPrefix("• ") || line.hasPrefix("- ") {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text("•").font(Theme.sans(15))
                        Text(String(line.dropFirst(2))).font(Theme.sans(15)).fixedSize(horizontal: false, vertical: true)
                    }
                } else if !line.isEmpty {
                    Text(line).font(Theme.sans(15)).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .textSelection(.enabled)
    }
}
