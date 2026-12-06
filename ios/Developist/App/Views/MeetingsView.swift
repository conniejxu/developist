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
                Text(store.studio ? "Every call with this client, with recordings turned into notes." : "Calls are optional. Book one if it helps; notes from each call are saved here.")
                    .font(Theme.sans(14)).foregroundStyle(Theme.graphite)
                if store.studio {
                    if store.talk == .messages {
                        Label("They prefer messages. Only schedule a call if they ask for one.", systemImage: "text.bubble")
                            .font(Theme.sans(13, weight: .medium)).foregroundStyle(Theme.clay)
                    }
                    Button { scheduling = true } label: { Label("Schedule a call", systemImage: "plus") }.buttonStyle(PrimaryButtonStyle())
                } else {
                    Button { booking = true } label: { Label("Book a call", systemImage: "calendar.badge.plus") }
                        .buttonStyle(store.talk == .messages ? AnyButtonStyle(SecondaryButtonStyle()) : AnyButtonStyle(PrimaryButtonStyle()))
                    if store.talk == .messages {
                        Text("You've chosen messages only, so we'll never ask for a call. The button is here if you ever want one.")
                            .font(Theme.sans(12)).foregroundStyle(Theme.graphite).fixedSize(horizontal: false, vertical: true)
                    }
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

    /// Open slots, grouped by day (hours, buffers, notice, days off, and daily limit all applied).
    private var days: [(Date, [Date])] { availability.openSlots(minutes: minutes, busy: busy) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    SectionTitle(upright: "Book a", italic: "call", size: 34)
                    if booked == nil {
                        Text("Totally optional. Anything we'd cover on a call can also happen in messages.")
                            .font(Theme.sans(14)).foregroundStyle(Theme.graphite).fixedSize(horizontal: false, vertical: true)
                    }
                    if let booked {
                        VStack(alignment: .leading, spacing: 10) {
                            Label("Booked for \(booked.formatted(.dateTime.weekday(.wide).month().day().hour().minute()))", systemImage: "checkmark.circle.fill")
                                .font(Theme.sans(16, weight: .semibold)).foregroundStyle(Theme.moss)
                            Text("You'll get a reminder an hour before.").font(Theme.sans(14)).foregroundStyle(Theme.graphite)
                            AddToCalendarButton(title: "Call with The Developist", start: booked, minutes: minutes, notes: topic)
                            Button("Done") { dismiss() }.buttonStyle(PrimaryButtonStyle())
                        }.card()
                    } else {
                        Picker("Length", selection: $minutes) {
                            ForEach(availability.callLengths, id: \.self) { Text("\($0) min").tag($0) }
                        }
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
                                ForEach(Availability.allPlaces.filter { availability.meetPlaces.contains($0.0) }, id: \.0) { p in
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
        if let s: [StudioSettings] = try? await API.shared.select("developist_settings", ["id": "eq.1"]), let a = s.first?.availability {
            availability = a
            if !a.callLengths.contains(minutes) { minutes = a.callLengths.contains(30) ? 30 : (a.callLengths.first ?? 30) }
            if !a.meetPlaces.contains(place) { place = a.meetPlaces.first ?? "facetime" }
        }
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
    @State private var saved = Availability.standard
    @State private var loaded = false
    @State private var busy: [(Date, Int)] = []
    @State private var saving = false
    @State private var savedTick = 0
    @State private var showSaved = false
    @State private var error: String?
    @State private var addingDayOff = false
    @State private var previewDay: Date?

    private let notices: [(Int, String)] = [(2, "2 hours"), (4, "4 hours"), (12, "12 hours"), (24, "1 day"), (48, "2 days"), (72, "3 days")]
    private let zones = ["America/New_York", "America/Chicago", "America/Denver", "America/Phoenix", "America/Los_Angeles",
                         "America/Anchorage", "Pacific/Honolulu", "Europe/London"]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 30) {
                VStack(alignment: .leading, spacing: 8) {
                    SectionTitle(upright: "When clients", italic: "can book", size: 36)
                    Text(a.summary).font(Theme.sans(14, weight: .medium)).foregroundStyle(Theme.graphite)
                        .contentTransition(.numericText())
                }
                weeklyHours
                calls
                notice
                daysOff
                timeZone
                preview
                if let error { Text(error).font(Theme.sans(13)).foregroundStyle(Theme.clay) }
            }
            .padding(.horizontal, 20)
            .padding(.top, 4)
            .padding(.bottom, 40)
            .animation(.snappy(duration: 0.25), value: a)
        }
        .linenScreen()
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button(saving ? "Saving" : "Save") { Task { await save() } }
                    .font(Theme.sans(16, weight: .semibold))
                    .disabled(a == saved || saving || !loaded)
            }
        }
        .overlay(alignment: .bottom) {
            if showSaved {
                Label("Saved", systemImage: "checkmark")
                    .font(Theme.sans(14, weight: .semibold)).foregroundStyle(Theme.linen)
                    .padding(.horizontal, 18).padding(.vertical, 10)
                    .background(Theme.ink, in: Capsule())
                    .padding(.bottom, 18)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .sensoryFeedback(.success, trigger: savedTick)
        .sensoryFeedback(.selection, trigger: a)
        .sheet(isPresented: $addingDayOff) { DayOffSheet { add in addDayOff(add) } }
        .task { await load() }
    }

    // MARK: Sections

    private func section<C: View>(_ title: String, note: String? = nil, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Eyebrow(text: title)
                if let note { Text(note).font(Theme.sans(13)).foregroundStyle(Theme.graphite) }
            }
            content()
        }
    }

    private var weeklyHours: some View {
        section("Weekly hours") {
            VStack(spacing: 0) {
                ForEach(Array([2, 3, 4, 5, 6, 7, 1].enumerated()), id: \.element) { i, d in
                    dayRow(d)
                    if i < 6 { Rectangle().fill(Theme.hairline).frame(height: 1) }
                }
            }
            .padding(.horizontal, 16)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Theme.hairline))
            if let first = a.week.first, a.week.count > 1, Set(a.week.map { $0.start + $0.end }).count > 1 {
                Button("Use \(Calendar.current.weekdaySymbols[first.day - 1])'s hours every day") {
                    a.hours = a.week.map { .init(day: $0.day, start: first.start, end: first.end) }
                }
                .font(Theme.sans(13, weight: .medium)).foregroundStyle(Theme.ink)
            }
        }
    }

    private func dayRow(_ d: Int) -> some View {
        let on = a.week.contains { $0.day == d }
        return HStack(spacing: 10) {
            Text(Calendar.current.shortWeekdaySymbols[d - 1])
                .font(Theme.sans(15, weight: .semibold)).foregroundStyle(on ? Theme.ink : Theme.graphite)
                .frame(width: 40, alignment: .leading)
            if on {
                HStack(spacing: 6) {
                    DatePicker("Start", selection: time(d, \.start), displayedComponents: .hourAndMinute).labelsHidden()
                    DatePicker("End", selection: time(d, \.end), displayedComponents: .hourAndMinute).labelsHidden()
                }
                .fixedSize()
            } else {
                Text("Unavailable").font(Theme.sans(14)).foregroundStyle(Theme.graphite)
            }
            Spacer(minLength: 0)
            Toggle("", isOn: Binding(get: { on }, set: { setDay(d, on: $0) })).labelsHidden().tint(Theme.moss)
        }
        .frame(minHeight: 52)
    }

    private var calls: some View {
        section("Calls") {
            VStack(alignment: .leading, spacing: 0) {
                settingRow("Lengths clients can pick") {
                    HStack(spacing: 6) {
                        ForEach(Availability.allLengths, id: \.self) { m in
                            let picked = a.callLengths.contains(m)
                            Button { toggleLength(m) } label: { Pill(text: "\(m)", selected: picked) }.buttonStyle(.plain)
                        }
                        Text("min").font(Theme.sans(13)).foregroundStyle(Theme.graphite)
                    }
                }
                divider
                settingRow("Start times every") {
                    Picker("", selection: $a.slot) { Text("15 min").tag(15); Text("30 min").tag(30); Text("1 hr").tag(60) }
                        .pickerStyle(.segmented)
                }
                divider
                settingRow("Free time around each call", note: "Kept open before and after, so calls never run back to back.") {
                    Picker("", selection: Binding(get: { a.bufferMinutes }, set: { a.buffer = $0 })) {
                        Text("None").tag(0); Text("10 min").tag(10); Text("15 min").tag(15); Text("30 min").tag(30)
                    }
                    .pickerStyle(.segmented)
                }
                divider
                HStack {
                    Text("Most calls in a day").font(Theme.sans(15))
                    Spacer()
                    Text(a.dailyLimit == 0 ? "No limit" : "\(a.dailyLimit)").font(Theme.sans(15, weight: .medium)).monospacedDigit()
                    Stepper("", value: Binding(get: { a.dailyLimit }, set: { a.maxPerDay = $0 }), in: 0...8).labelsHidden()
                }
                .padding(.vertical, 12)
                divider
                settingRow("How to meet") {
                    FlowLayout(spacing: 6) {
                        ForEach(Availability.allPlaces, id: \.0) { p in
                            Button { togglePlace(p.0) } label: { Pill(text: p.1, selected: a.meetPlaces.contains(p.0)) }.buttonStyle(.plain)
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Theme.hairline))
        }
    }

    private var notice: some View {
        section("Notice") {
            VStack(spacing: 0) {
                HStack {
                    Text("Minimum notice").font(Theme.sans(15))
                    Spacer()
                    Picker("", selection: $a.leadHours) { ForEach(notices, id: \.0) { Text($0.1).tag($0.0) } }
                        .pickerStyle(.menu).tint(Theme.ink)
                }
                .padding(.vertical, 6)
                divider
                HStack {
                    Text("Book up to").font(Theme.sans(15))
                    Spacer()
                    Picker("", selection: $a.weeks) { ForEach(1...8, id: \.self) { Text("\($0) week\($0 == 1 ? "" : "s") ahead").tag($0) } }
                        .pickerStyle(.menu).tint(Theme.ink)
                }
                .padding(.vertical, 6)
            }
            .padding(.horizontal, 16)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Theme.hairline))
        }
    }

    private var upcomingDaysOff: [(String, Date)] {
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; f.locale = Locale(identifier: "en_US_POSIX"); f.timeZone = a.timeZone
        let today = Calendar.current.startOfDay(for: Date())
        return (a.daysOff ?? []).compactMap { s in f.date(from: s).map { (s, $0) } }.filter { $0.1 >= today }.sorted { $0.1 < $1.1 }
    }

    private var daysOff: some View {
        section("Days off", note: "Holidays, trips, or busy days. No one can book these.") {
            VStack(spacing: 0) {
                let list = upcomingDaysOff
                ForEach(Array(list.enumerated()), id: \.element.0) { i, item in
                    HStack {
                        Text(item.1.formatted(.dateTime.weekday(.wide).month(.wide).day())).font(Theme.sans(15))
                        Spacer()
                        Button { a.daysOff?.removeAll { $0 == item.0 } } label: {
                            Image(systemName: "xmark").font(.system(size: 12, weight: .semibold)).foregroundStyle(Theme.graphite)
                                .frame(width: 30, height: 30)
                        }
                        .accessibilityLabel("Remove")
                    }
                    .padding(.vertical, 8)
                    if i < list.count - 1 { divider }
                }
                if !list.isEmpty { divider }
                Button { addingDayOff = true } label: {
                    HStack { Text("Add a day off").font(Theme.sans(15, weight: .medium)); Spacer(); Image(systemName: "plus").font(.system(size: 13, weight: .semibold)) }
                        .foregroundStyle(Theme.ink).padding(.vertical, 14).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 16)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Theme.hairline))
        }
    }

    private var timeZone: some View {
        section("Time zone", note: "Your hours are in this zone. Clients see times in their own.") {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(a.timeZone.localizedName(for: .generic, locale: .current) ?? a.tz).font(Theme.sans(15, weight: .medium))
                    Text(a.tz.replacingOccurrences(of: "_", with: " ")).font(Theme.sans(12)).foregroundStyle(Theme.graphite)
                }
                Spacer()
                Menu {
                    Button("Use this iPhone's (\(TimeZone.current.abbreviation() ?? ""))") { a.tz = TimeZone.current.identifier }
                    Divider()
                    ForEach(zones, id: \.self) { z in
                        Button(TimeZone(identifier: z)?.localizedName(for: .generic, locale: .current) ?? z) { a.tz = z }
                    }
                } label: {
                    Text("Change").font(Theme.sans(14, weight: .semibold)).foregroundStyle(Theme.ink)
                }
            }
            .card()
        }
    }

    private var preview: some View {
        let minutes = a.callLengths.contains(30) ? 30 : (a.callLengths.first ?? 30)
        let open = a.openSlots(minutes: minutes, busy: busy)
        let chosen = open.first { $0.0 == previewDay } ?? open.first
        return section("What clients see", note: "Open \(minutes)-minute times with your current settings, before saving.") {
            VStack(alignment: .leading, spacing: 14) {
                if let first = open.first?.1.first {
                    HStack(alignment: .firstTextBaseline) {
                        Text("Next opening").font(Theme.sans(13)).foregroundStyle(Theme.graphite)
                        Spacer()
                        Text(first.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day().hour().minute()))
                            .font(Theme.sans(14, weight: .semibold))
                    }
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(open.prefix(10), id: \.0) { d, slots in
                                let on = d == chosen?.0
                                Button { previewDay = d } label: {
                                    VStack(spacing: 1) {
                                        Text(d.formatted(.dateTime.weekday(.abbreviated))).font(Theme.sans(11, weight: .medium))
                                        Text(d.formatted(.dateTime.day())).font(Theme.serif(22))
                                        Text("\(slots.count)").font(Theme.sans(10)).opacity(0.7)
                                    }
                                    .frame(width: 52, height: 68)
                                    .background(on ? Theme.ink : Theme.linen, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                                    .foregroundStyle(on ? Theme.linen : Theme.ink)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    if let chosen {
                        FlowLayout(spacing: 6) {
                            ForEach(chosen.1, id: \.self) { t in
                                Text(t.formatted(date: .omitted, time: .shortened)).font(Theme.sans(13, weight: .medium))
                                    .padding(.horizontal, 10).padding(.vertical, 6)
                                    .overlay(Capsule().stroke(Theme.hairline))
                            }
                        }
                    }
                    Text("\(open.reduce(0) { $0 + $1.1.count }) open times over the next \(a.weeks) week\(a.weeks == 1 ? "" : "s")")
                        .font(Theme.sans(12)).foregroundStyle(Theme.graphite)
                } else {
                    Text("No open times with these settings. Turn on a day or shorten the notice.")
                        .font(Theme.sans(14)).foregroundStyle(Theme.graphite)
                }
            }
            .card()
        }
    }

    private var divider: some View { Rectangle().fill(Theme.hairline).frame(height: 1) }

    private func settingRow<C: View>(_ title: String, note: String? = nil, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(Theme.sans(15))
            if let note { Text(note).font(Theme.sans(12)).foregroundStyle(Theme.graphite).fixedSize(horizontal: false, vertical: true) }
            content()
        }
        .padding(.vertical, 14)
    }

    // MARK: Editing

    private func time(_ d: Int, _ key: WritableKeyPath<Availability.DayHours, String>) -> Binding<Date> {
        Binding(get: {
            let s = a.week.first { $0.day == d }?[keyPath: key] ?? "10:00"
            let p = s.split(separator: ":").compactMap { Int($0) }
            return Calendar.current.date(bySettingHour: p.first ?? 10, minute: p.count > 1 ? p[1] : 0, second: 0, of: Date(timeIntervalSinceReferenceDate: 0)) ?? Date()
        }, set: { new in
            let c = Calendar.current.dateComponents([.hour, .minute], from: new)
            var w = a.week
            if let i = w.firstIndex(where: { $0.day == d }) {
                w[i][keyPath: key] = String(format: "%02d:%02d", c.hour ?? 0, (c.minute ?? 0) / 5 * 5)
                if w[i].end <= w[i].start { w[i].end = String(format: "%02d:%02d", min((c.hour ?? 0) + 1, 23), (c.minute ?? 0) / 5 * 5) }
            }
            a.hours = w
        })
    }

    private func setDay(_ d: Int, on: Bool) {
        var w = a.week
        if on {
            let like = w.first ?? .init(day: d, start: "10:00", end: "16:00")
            w.append(.init(day: d, start: like.start, end: like.end))
        } else {
            w.removeAll { $0.day == d }
        }
        a.hours = w.sorted { $0.day < $1.day }
        a.days = a.hours!.map(\.day)
    }

    private func toggleLength(_ m: Int) {
        var l = a.callLengths
        if l.contains(m) { if l.count > 1 { l.removeAll { $0 == m } } } else { l.append(m) }
        a.lengths = l.sorted()
    }

    private func togglePlace(_ p: String) {
        var l = a.meetPlaces
        if l.contains(p) { if l.count > 1 { l.removeAll { $0 == p } } } else { l.append(p) }
        a.places = Availability.allPlaces.map(\.0).filter { l.contains($0) }
    }

    private func addDayOff(_ date: Date) {
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; f.locale = Locale(identifier: "en_US_POSIX")
        let s = f.string(from: date)
        var l = a.daysOff ?? []
        if !l.contains(s) { l.append(s) }
        a.daysOff = l.sorted()
    }

    // MARK: Load and save

    private func load() async {
        if let s: [StudioSettings] = try? await API.shared.select("developist_settings", ["id": "eq.1"]), let v = s.first?.availability {
            a = v
        }
        // Normalize so an untouched page isn't marked as changed.
        a.hours = a.week; a.buffer = a.bufferMinutes; a.maxPerDay = a.dailyLimit; a.lengths = a.callLengths; a.places = a.meetPlaces
        a.daysOff = a.daysOff ?? []
        saved = a
        loaded = true
        struct Busy: Decodable { let startsAt: Date; let minutes: Int }
        let from = API.iso(Date()), to = API.iso(Date().addingTimeInterval(Double(9 * 7) * 86_400))
        if let b: [Busy] = try? await API.shared.rpc("developist_busy", ["from_ts": from, "to_ts": to]) {
            busy = b.map { ($0.startsAt, $0.minutes) }
        }
    }

    private func save() async {
        saving = true; error = nil; defer { saving = false }
        do {
            try await API.shared.updateWhere("developist_settings", ["id": "eq.1"], ["availability": a.json, "updated_at": API.iso(Date())])
            saved = a
            savedTick += 1
            withAnimation(.spring(duration: 0.3)) { showSaved = true }
            try? await Task.sleep(for: .seconds(1.6))
            withAnimation(.easeOut(duration: 0.25)) { showSaved = false }
        } catch { self.error = error.localizedDescription }
    }
}

/// Pick a day to block off.
private struct DayOffSheet: View {
    var onAdd: (Date) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var day = Calendar.current.date(byAdding: .day, value: 1, to: Date()) ?? Date()

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 12) {
                DatePicker("Day off", selection: $day, in: Date()..., displayedComponents: .date)
                    .datePickerStyle(.graphical).tint(Theme.ink)
                Button("Block \(day.formatted(.dateTime.weekday(.wide).month().day()))") { onAdd(day); dismiss() }
                    .buttonStyle(PrimaryButtonStyle())
            }
            .padding(20)
            .linenScreen()
            .navigationTitle("Add a day off").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        }
        .presentationDetents([.large])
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
