import SwiftUI
import Charts
import TrioCore
import AppKit

struct Dashboard: View {
    @EnvironmentObject var model: AppModel
    @State private var showConnection = false
    @State private var workspace = 1

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 14) {
                Label("TrioPC", systemImage: "circle.hexagongrid.fill").font(DeskTheme.identity)
                Spacer()
                Picker("Workspace", selection: $workspace) {
                    Text("Bolus").tag(1); Text("Glucose").tag(0); Text("Command lab").tag(2)
                }.pickerStyle(.segmented).labelsHidden().frame(width: 300)
                Spacer()
                Button { showConnection = true } label: { Image(systemName: "slider.horizontal.3") }
                    .help("Connection settings").accessibilityLabel("Connection settings").buttonStyle(.borderless)
            }.padding(.horizontal, 28).frame(height: 64)
            Divider().overlay(DeskTheme.rule)
            ScrollView {
                VStack(alignment: .leading, spacing: DeskTheme.gap) {
                    if let error = model.error {
                        Label(error, systemImage: "exclamationmark.triangle").foregroundStyle(DeskTheme.warning)
                    }
                    if workspace == 2 { CommandLab() }
                    else if workspace == 1 { StockBolusPanel(openConnection: { showConnection = true }) }
                    else { overview }
                }.frame(maxWidth: 1000, alignment: .leading).padding(28).frame(maxWidth: .infinity)
            }
        }.font(DeskTheme.body).foregroundStyle(DeskTheme.ink).background(DeskTheme.canvas).tint(DeskTheme.accent)
            .sheet(isPresented: $showConnection) { ConnectionView().padding(28).frame(width: 480) }
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
                Task { await model.refresh() }
            }
            .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didWakeNotification)) { _ in
                Task { await model.refresh() }
            }
    }

    private var overview: some View {
        VStack(alignment: .leading, spacing: DeskTheme.gap) {
            HStack(spacing: 12) {
                Label(model.demo ? "Sample data" : "Nightscout", systemImage: model.demo ? "testtube.2" : "network")
                    .foregroundStyle(model.demo ? DeskTheme.warning : DeskTheme.muted)
                Text(model.demo ? "Connect your server to see your readings." : "Monitoring only").foregroundStyle(DeskTheme.muted)
                Spacer()
                if model.demo {
                    Button("Connect Nightscout") { showConnection = true }.buttonStyle(.bordered)
                } else {
                    Button(model.refreshing ? "Refreshing…" : "Refresh", systemImage: "arrow.clockwise") { Task { await model.refresh() } }
                        .disabled(model.refreshing)
                }
            }.font(DeskTheme.label)

            VStack(alignment: .leading, spacing: 26) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Current glucose").font(DeskTheme.section)
                        HStack(alignment: .firstTextBaseline, spacing: 12) {
                            Text(model.latest.map { model.formatted($0.sgv) } ?? "—").font(DeskTheme.number)
                            Text(model.latest?.arrow ?? "").font(DeskTheme.trend).foregroundStyle(DeskTheme.accent)
                            Text(model.unit).foregroundStyle(DeskTheme.muted)
                        }
                        readingAge
                        if let reading = model.latest {
                            Text(reading.sgv < 70 ? "Below 70–180 mg/dL reference range" : (reading.sgv > 180 ? "Above 70–180 mg/dL reference range" : "Within 70–180 mg/dL reference range"))
                                .font(DeskTheme.label)
                                .foregroundStyle(reading.sgv < 70 || reading.sgv > 180 ? DeskTheme.warning : DeskTheme.muted)
                        }
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 6) {
                        Text(model.demo ? "Demo workspace" : "Your Nightscout").font(DeskTheme.label)
                        Text(model.demo ? "No device connected" : "Updates every minute").font(DeskTheme.small)
                    }.foregroundStyle(DeskTheme.muted).padding(.top, 4)
                }
                GlucoseChart()
            }.padding(24).deskSurface()
            GlucoseSummaryPanel()
            treatments
        }
    }

    private var readingAge: some View {
        TimelineView(.periodic(from: .now, by: 30)) { context in
            if model.demo {
                Text("Illustrative values, not your glucose").foregroundStyle(DeskTheme.muted)
            } else if let reading = model.latest {
                let age = context.date.timeIntervalSince(reading.timestamp)
                Label(age < -60 ? "Reading timestamp is in the future" : "Reading \(max(0, Int(age / 60))) min ago\(age > 600 ? ", data is stale" : "")",
                      systemImage: age > 600 || age < -60 ? "exclamationmark.clock" : "clock")
                    .foregroundStyle(age > 600 || age < -60 ? DeskTheme.warning : DeskTheme.muted)
            } else { Text("Waiting for a reading").foregroundStyle(DeskTheme.muted) }
        }.font(DeskTheme.label)
    }

    private var treatments: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Recent treatments").font(DeskTheme.section)
                Spacer()
                Text("From Nightscout").font(DeskTheme.label).foregroundStyle(DeskTheme.muted)
            }
            if model.treatments.isEmpty {
                HStack(spacing: 14) {
                    Image(systemName: "list.bullet.rectangle").font(DeskTheme.trend).foregroundStyle(DeskTheme.muted)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(model.demo ? "Your history belongs here" : "No recent treatments")
                        Text(model.demo ? "Connect your server to see meals and insulin entries." : "Nightscout did not return treatment entries.")
                            .font(DeskTheme.label).foregroundStyle(DeskTheme.muted)
                    }
                    Spacer()
                }.padding(.vertical, 18)
            } else {
                ForEach(model.treatments.prefix(8)) { treatment in
                    HStack(spacing: 14) {
                        Image(systemName: treatment.insulin != nil ? "drop" : "fork.knife").foregroundStyle(DeskTheme.muted).frame(width: 20)
                        Text(treatment.eventType ?? "Treatment").frame(maxWidth: .infinity, alignment: .leading)
                        Text(treatment.insulin.map { String(format: "%.2f U", $0) } ?? "—").monospacedDigit().frame(width: 70, alignment: .trailing)
                        Text(treatment.carbs.map { String(format: "%.0f g", $0) } ?? "—").monospacedDigit().frame(width: 55, alignment: .trailing)
                        Text(treatment.timeLabel).font(DeskTheme.label).foregroundStyle(DeskTheme.muted).frame(width: 115, alignment: .trailing)
                    }.padding(.vertical, 8)
                    Divider().overlay(DeskTheme.rule)
                }
            }
            Text("History can be delayed. It does not confirm a pending command.").font(DeskTheme.small).foregroundStyle(DeskTheme.muted)
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct GlucoseSummaryPanel: View {
    @EnvironmentObject var model: AppModel
    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            let summary = GlucoseReadingSummary(readings: model.readings, now: context.date)
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Last 24 hours").font(DeskTheme.section)
                        Text(model.demo ? "Sample readings" : "Available Nightscout readings").font(DeskTheme.label).foregroundStyle(DeskTheme.muted)
                    }
                    Spacer()
                    if let summary { Text("\(summary.count) readings").font(DeskTheme.label).foregroundStyle(DeskTheme.muted) }
                }
                if let summary {
                    HStack(spacing: 20) {
                        summaryValue("Below 70", count: summary.below, total: summary.count, color: DeskTheme.warning)
                        summaryValue("70–180", count: summary.inRange, total: summary.count, color: DeskTheme.accent)
                        summaryValue("Above 180", count: summary.above, total: summary.count, color: DeskTheme.warning)
                        VStack(alignment: .leading, spacing: 5) {
                            Text("Average").font(DeskTheme.label).foregroundStyle(DeskTheme.muted)
                            Text("\(model.formatted(summary.mean)) \(model.unit)").font(DeskTheme.section).monospacedDigit()
                        }.frame(maxWidth: .infinity, alignment: .leading)
                    }
                    Text("Percentages count available readings, not time in range. Missing readings and gaps are excluded; this may not represent the full day. Limits shown in mg/dL; individual targets vary.")
                        .font(DeskTheme.small).foregroundStyle(DeskTheme.muted)
                } else {
                    Text("No usable readings in the last 24 hours.").font(DeskTheme.label).foregroundStyle(DeskTheme.muted)
                }
            }.padding(24).frame(maxWidth: .infinity, alignment: .leading).deskSurface()
        }
    }

    private func summaryValue(_ title: String, count: Int, total: Int, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title + " mg/dL").font(DeskTheme.label).foregroundStyle(DeskTheme.muted)
            Text("\(Int((100.0 * Double(count) / Double(total)).rounded()))%")
                .font(DeskTheme.section).foregroundStyle(color).monospacedDigit()
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct GlucoseChart: View {
    @EnvironmentObject var model: AppModel
    @State private var hours = 6
    private var readings: [Glucose] {
        let end = model.latest?.timestamp ?? Date()
        return model.readings.filter { $0.timestamp >= end.addingTimeInterval(-Double(hours) * 3600) }
    }
    private var yDomain: ClosedRange<Double> {
        let values = readings.map { model.mmol ? $0.sgv / 18 : $0.sgv }
        let padding = model.mmol ? 1.0 : 18.0
        let lower = model.mmol ? 70.0 / 18 : 70.0
        let upper = model.mmol ? 180.0 / 18 : 180.0
        return max(0, min(values.min() ?? lower, lower) - padding)...(max(values.max() ?? upper, upper) + padding)
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                Text("History").font(DeskTheme.label).foregroundStyle(DeskTheme.muted)
                Spacer()
                Picker("History window", selection: $hours) {
                    Text("3h").tag(3); Text("6h").tag(6); Text("24h").tag(24)
                }.pickerStyle(.segmented).labelsHidden().frame(width: 150)
            }
            if readings.isEmpty {
                ContentUnavailableView("No glucose readings", systemImage: "waveform.path.ecg", description: Text("Check your connection to Nightscout."))
                    .frame(height: 190)
            } else {
                Chart {
                    RectangleMark(yStart: .value("Range lower", model.mmol ? 70.0 / 18 : 70.0),
                                  yEnd: .value("Range upper", model.mmol ? 180.0 / 18 : 180.0))
                        .foregroundStyle(DeskTheme.accent.opacity(0.10))
                    RuleMark(y: .value("Upper reference", model.mmol ? 180.0 / 18 : 180.0))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                        .foregroundStyle(DeskTheme.warning)
                    RuleMark(y: .value("Lower reference", model.mmol ? 70.0 / 18 : 70.0))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                        .foregroundStyle(DeskTheme.warning)
                    ForEach(Array(glucoseSegments(readings).enumerated()), id: \.offset) { index, segment in
                        ForEach(Array(segment.enumerated()), id: \.offset) { _, reading in
                            LineMark(x: .value("Time", reading.timestamp), y: .value(model.unit, model.mmol ? reading.sgv / 18 : reading.sgv), series: .value("Segment", index))
                                .lineStyle(StrokeStyle(lineWidth: 2.5)).foregroundStyle(DeskTheme.accent)
                            PointMark(x: .value("Time", reading.timestamp), y: .value(model.unit, model.mmol ? reading.sgv / 18 : reading.sgv))
                                .symbolSize(12).foregroundStyle(DeskTheme.accent)
                        }
                    }
                    if let last = readings.last {
                        PointMark(x: .value("Time", last.timestamp), y: .value(model.unit, model.mmol ? last.sgv / 18 : last.sgv))
                            .symbolSize(35).foregroundStyle(DeskTheme.accent)
                    }
                }.chartYScale(domain: yDomain)
                    .chartXScale(range: .plotDimension(padding: 20))
                    .chartYAxis { AxisMarks(position: .trailing, values: .automatic(desiredCount: 4)) { _ in
                        AxisGridLine().foregroundStyle(DeskTheme.rule)
                        AxisValueLabel().font(DeskTheme.small)
                    } }
                    .chartXAxis { AxisMarks(values: .automatic(desiredCount: 5)) { _ in
                        AxisValueLabel(format: .dateTime.hour().minute()).font(DeskTheme.small)
                    } }
                    .frame(height: 190)
                    .accessibilityLabel("Glucose history chart. Latest reading \(model.latest.map { model.formatted($0.sgv) } ?? "unavailable") \(model.unit).")
            }
            Text(model.mmol
                 ? "Shaded reference range: 3.9–10.0 mmol/L (70–180 mg/dL). Gaps over 10 minutes are not connected."
                 : "Shaded reference range: 70–180 mg/dL. Gaps over 10 minutes are not connected.")
                .font(DeskTheme.small).foregroundStyle(DeskTheme.muted)
        }
    }
}

struct ConnectionView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Label("Your Nightscout", systemImage: "network").font(DeskTheme.title)
            Text("Connect directly to your home server.").foregroundStyle(DeskTheme.muted)
            VStack(alignment: .leading, spacing: 8) {
                Text("Server address").font(DeskTheme.label)
                TextField("https://nightscout.example.com", text: $model.address).textFieldStyle(.roundedBorder)
                    .accessibilityLabel("Nightscout HTTPS address")
            }
            VStack(alignment: .leading, spacing: 8) {
                Text("API secret").font(DeskTheme.label)
                SecureField("Optional for public sites", text: $model.secret).textFieldStyle(.roundedBorder)
                Label("Stored in this Mac’s Keychain", systemImage: "lock").font(DeskTheme.small).foregroundStyle(DeskTheme.muted)
            }
            Picker("Glucose units", selection: $model.mmol) {
                Text("mmol/L").tag(true); Text("mg/dL").tag(false)
            }.pickerStyle(.segmented)
            if let error = model.error { Text(error).font(DeskTheme.label).foregroundStyle(DeskTheme.warning) }
            Divider()
            HStack {
                Button("Use sample data") { model.loadDemo(); dismiss() }
                Spacer()
                Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
                Button(model.refreshing ? "Connecting…" : "Connect") {
                    Task { await model.connect(); if model.error == nil { dismiss() } }
                }.buttonStyle(.borderedProminent).disabled(model.refreshing).keyboardShortcut(.defaultAction)
            }
        }.font(DeskTheme.body).tint(DeskTheme.accent).onAppear { model.readSavedSecret() }
    }
}

struct CommandLab: View {
    @EnvironmentObject var model: AppModel
    @State private var amount = "1.00"
    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Practice the unexpected.").font(DeskTheme.title)
                Text("Simulated commands only. No insulin is sent.").foregroundStyle(DeskTheme.muted)
            }
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Simulated bolus").font(DeskTheme.label).foregroundStyle(DeskTheme.muted)
                    HStack {
                        TextField("Units", text: $amount).textFieldStyle(.roundedBorder).frame(width: 100).accessibilityLabel("Simulated bolus units")
                        Text("U").foregroundStyle(DeskTheme.muted)
                    }
                }
                Spacer()
                Button("Create simulation") { model.simulate(units: amount) }
                    .buttonStyle(.borderedProminent).disabled(model.command != nil && model.command?.state.terminal == false)
            }
            if let command = model.command {
                Divider()
                Text(command.state.label).font(DeskTheme.section)
                HStack {
                    Text("Requested: \(NSDecimalNumber(decimal: command.requestedUnits).stringValue) U").monospacedDigit()
                    if let delivered = command.deliveredUnits { Text("Simulated delivered: \(NSDecimalNumber(decimal: delivered).stringValue) U").monospacedDigit() }
                }
                if !command.state.terminal {
                    ViewThatFits {
                        HStack { simulationButtons(command) }
                        VStack(alignment: .leading) { simulationButtons(command) }
                    }
                }
                Text(command.id.uuidString).font(DeskTheme.code).textSelection(.enabled).foregroundStyle(DeskTheme.muted)
                Button("Reset simulation") { model.command = nil; model.commandError = nil }
            }
            if let error = model.commandError { Text(error).foregroundStyle(DeskTheme.warning) }
            Divider()
            Label("Command lab is a simulation workspace. Stock-Trio controls are in Bolus.", systemImage: "lock.shield").font(DeskTheme.label).foregroundStyle(DeskTheme.muted)
            Divider()
            PushDiagnostics()
            Divider()
            ResponseHistoryPanel()
        }.padding(24).frame(maxWidth: .infinity, alignment: .leading).deskSurface()
    }
    @ViewBuilder private func simulationButtons(_ command: SimulatedCommand) -> some View {
        if command.state == .submitted { Button("Reject") { model.advance(.rejected) } }
        if command.state != .started { Button("Started") { model.advance(.started) } }
        Button("Lose response") { model.advance(.uncertain) }
        Button("Stop at 50%") { model.advance(.partial) }
        Button("Complete") { model.advance(.completed) }
    }
}

private struct StockBolusPanel: View {
    let openConnection: () -> Void
    @EnvironmentObject var app: AppModel
    @ObservedObject private var control = StockBolusController.shared
    @ObservedObject private var push = PushReceiver.shared
    @ObservedObject private var replyTest = APNsSenderModel.shared
    @State private var review: StockBolusDraft?
    @State private var checkedPhone = false
    @State private var showSetup = true
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Send a bolus request").font(DeskTheme.title)
            Text("Send a manually entered amount to your connected Trio app for its own safety checks.")
                .font(DeskTheme.label).foregroundStyle(DeskTheme.muted)
            Text("Experimental: insulin delivery is not verified by TrioPC. Check the outcome in Trio on your phone. Remote cancellation is unavailable.")
                .font(DeskTheme.label).foregroundStyle(DeskTheme.warning)
            VStack(alignment: .leading, spacing: 8) {
                Text("Before you review").font(DeskTheme.section)
                Label(app.demo ? "Connect Nightscout" : (app.bolusReadingIsFresh ? "Recent glucose available" : "A recent glucose reading is required"),
                      systemImage: !app.demo && app.bolusReadingIsFresh ? "checkmark.circle" : "circle")
                Label(control.profile == nil ? "Find your Trio app below" : "Trio profile loaded",
                      systemImage: control.profile == nil ? "circle" : "checkmark.circle")
                Label(control.saved ? "Control settings saved" : "Save your control settings below",
                      systemImage: control.saved ? "checkmark.circle" : "circle")
                Label(control.needsPhoneReview ? "Review the previous attempt on your phone" : (control.journalAvailable ? "Check the attempt history below" : "Attempt history needs attention"),
                      systemImage: control.needsPhoneReview || !control.journalAvailable ? "exclamationmark.circle" : "clock")
                Text("TrioPC checks the target, credentials and attempt history again during review and sending.")
                    .font(DeskTheme.small).foregroundStyle(DeskTheme.muted)
                if app.demo { Button("Connect Nightscout", action: openConnection) }
            }.font(DeskTheme.label).padding(14).frame(maxWidth: .infinity, alignment: .leading)
                .background(DeskTheme.accentWash, in: RoundedRectangle(cornerRadius: 10))
            DisclosureGroup("Connection and control settings", isExpanded: $showSetup) {
                VStack(alignment: .leading, spacing: 14) {
                    Text("1. Find your phone’s Trio app").font(DeskTheme.section)
                    Button("Read Trio profile from Nightscout") { Task { await control.discover(app: app) } }.disabled(app.demo || control.busy)
                    if let profile = control.profile {
                        Text("Trio app: \(profile.bundleID)").font(DeskTheme.code).textSelection(.enabled)
                        Text("Team: \(profile.teamID) · APNs: \(profile.environment.rawValue)").font(DeskTheme.small)
                        Text("Device fingerprint: \(profile.fingerprint.suffix(12))").font(DeskTheme.code).foregroundStyle(DeskTheme.muted)
                        Text("Profile published: \(profile.publishedAt.formatted())").font(DeskTheme.small).foregroundStyle(DeskTheme.muted)
                    }
                    Divider()
                    Text("2. Copy your existing Trio settings").font(DeskTheme.section)
                    Text("Remote-control shared secret").font(DeskTheme.label)
                    SecureField("Copy the secret from Trio on your phone", text: $control.sharedSecret).textFieldStyle(.roundedBorder)
                        .accessibilityLabel("Stock Trio shared secret")
                    HStack(alignment: .top, spacing: 16) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Maximum bolus (U)").font(DeskTheme.label)
                            TextField("Copy from Trio", text: $control.maximum).textFieldStyle(.roundedBorder)
                                .accessibilityLabel("Trio maximum bolus in units")
                            Text("The largest single bolus allowed in your current Trio settings.")
                                .font(DeskTheme.small).foregroundStyle(DeskTheme.muted)
                        }.frame(maxWidth: .infinity, alignment: .leading)
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Bolus increment (U)").font(DeskTheme.label)
                            TextField("Copy from Trio", text: $control.increment).textFieldStyle(.roundedBorder)
                                .accessibilityLabel("Trio bolus increment in units")
                            Text("The step size between allowed bolus amounts in Trio.")
                                .font(DeskTheme.small).foregroundStyle(DeskTheme.muted)
                        }.frame(maxWidth: .infinity, alignment: .leading)
                    }
                    Text("These are limits, not a dose to send. Copy both from your phone; TrioPC cannot read or verify them automatically. Use a decimal point.")
                        .font(DeskTheme.small).foregroundStyle(DeskTheme.muted)
                    Divider()
                    Text("3. Choose the Apple key used to reach your phone").font(DeskTheme.section)
                    Text("If your saved Mac key also permits notifications to Trio under the same Apple developer team, choose Use saved Mac key. Otherwise enter the Key ID and import the matching .p8 file below. Matching teams alone does not prove the key has access to Trio.")
                        .font(DeskTheme.small).foregroundStyle(DeskTheme.muted)
                    HStack {
                        Button("Use saved Mac key") { control.useMacProvider() }.disabled(control.profile == nil)
                    }
                    Text("Apple APNs Key ID").font(DeskTheme.label)
                    TextField("Key ID belonging to the .p8 file", text: $control.keyID).textFieldStyle(.roundedBorder)
                        .accessibilityLabel("APNs Key ID for Trio")
                    Button("Import matching .p8 key file…") { Task { await control.importProvider() } }
                    Text(control.providerDescription).font(DeskTheme.small).foregroundStyle(DeskTheme.muted)
                    Text("For replies: keep your Mac’s APNs key saved in Command lab. TrioPC includes that key inside the encrypted request so your phone can reply to this Mac.")
                        .font(DeskTheme.small).foregroundStyle(DeskTheme.muted)
                    Divider()
                    Text("4. Save, then verify below").font(DeskTheme.section)
                    Text("Saving stores these connection settings in this Mac’s Keychain. It does not send a bolus. After saving, verify the app and limits, then enable control for this session.")
                        .font(DeskTheme.small).foregroundStyle(DeskTheme.muted)
                    HStack {
                        Button("Save control settings") { control.saveConfiguration() }.disabled(control.profile == nil)
                        Button("Forget control settings") { control.forgetConfiguration() }
                    }
                }.padding(.top, 12).disabled(control.busy)
            }
            Toggle("I verified this is my Trio app and these limits match its current pump settings", isOn: $control.targetVerified)
                .disabled(control.profile == nil || control.busy)
            Toggle("Enable stock-Trio bolus control for this session", isOn: $control.enabled).disabled(control.busy)
            if app.demo { Text("Connect Nightscout in Connection settings first.").foregroundStyle(DeskTheme.warning) }
            else if !app.bolusReadingIsFresh {
                Text("A Nightscout glucose reading within 10 minutes is required by this prototype. Refresh before reviewing a bolus.")
                    .font(DeskTheme.label).foregroundStyle(DeskTheme.warning)
            }
            Text("Dose to request (U)").font(DeskTheme.label)
            Text("Enter a dose only when you intend to request it. Review opens a confirmation; sending requires Touch ID or your Mac password.")
                .font(DeskTheme.small).foregroundStyle(DeskTheme.muted)
            HStack {
                TextField("Manually entered bolus (U)", text: $control.amount).textFieldStyle(.roundedBorder)
                    .frame(maxWidth: 230).accessibilityLabel("Stock Trio bolus units")
                Button(control.busy ? "Working…" : "Review bolus…") { Task { review = await control.prepare(app: app) } }
                    .buttonStyle(.borderedProminent)
                    .disabled(control.busy || app.demo || !app.bolusReadingIsFresh || !control.enabled || !control.saved || !control.targetVerified || control.needsPhoneReview || !control.journalAvailable)
            }.disabled(control.busy)
            Text(control.message).font(DeskTheme.label).textSelection(.enabled)
            if !control.journalAvailable {
                Button("Retry loading attempt history") { Task { await control.retryJournal() } }
                    .disabled(control.busy)
            }
            if let attempt = control.latestAttempt {
                Divider()
                Text("Last local attempt: \(NSDecimalNumber(decimal: attempt.units).stringValue) U · \(attempt.createdAt.formatted())").font(DeskTheme.label)
                Text(submissionLabel(attempt.submission)).font(DeskTheme.label).foregroundStyle(DeskTheme.warning)
                if let reason = attempt.appleRejection {
                    Text("Apple reason: \(reason.rawValue)").font(DeskTheme.code)
                    Text(reason.guidance).font(DeskTheme.label)
                } else if attempt.submission == .rejectedByApple {
                    Text("The specific Apple error was not retained or recognised. It cannot be recovered from this record. Do not send a bolus just to test credentials.")
                        .font(DeskTheme.small).foregroundStyle(DeskTheme.muted)
                }
                if !attempt.phoneReviewCompleted {
                    Text("This attempt cannot be resent. Check Trio on your phone for delivery and any active bolus before preparing a separate new request.")
                        .font(DeskTheme.label)
                    Toggle("I checked the outcome in Trio on my phone", isOn: $checkedPhone)
                    Button("Record phone review") {
                        Task { await control.finishPhoneReview(); checkedPhone = false }
                    }.disabled(!checkedPhone || control.busy)
                } else { Text("Phone review recorded; delivery is not independently verified by TrioPC.").font(DeskTheme.small).foregroundStyle(DeskTheme.muted) }
            }
            Divider()
            Text("Replies from Trio").font(DeskTheme.section)
            Text(push.macReadiness).font(DeskTheme.small).foregroundStyle(DeskTheme.muted)
            Text("Checked automatically when you return to TrioPC or wake your Mac.")
                .font(DeskTheme.small).foregroundStyle(DeskTheme.muted)
            Text("Replies can be lost if macOS delays them or its push connection is unavailable. Use the Mac-only test below to check reception now. Registration and battery level do not guarantee delivery; a passed test checks reception at that moment.")
                .font(DeskTheme.small).foregroundStyle(DeskTheme.muted)
            Button("Check for existing replies") { Task { await push.recoverDeliveredReplies() } }
            Text("Checks notifications already on this Mac. Sends nothing to your phone.")
                .font(DeskTheme.small).foregroundStyle(DeskTheme.muted)
            Text(push.replyRecovery).font(DeskTheme.label)
            Button("Send a reply test to this Mac") { Task { await replyTest.testReplyPathToThisMac() } }
                .disabled(replyTest.busy || replyTest.test?.waiting == true || push.deviceToken == nil)
            Text("Sends one clearly labelled synthetic reply to this Mac, using the saved Mac key. No command is sent to Trio. Tests Mac reception, not the phone’s sending step.")
                .font(DeskTheme.small).foregroundStyle(DeskTheme.muted)
            if replyTest.replyTestRequested || replyTest.test?.replyFormat == true {
                Text(replyTest.message).font(DeskTheme.label).textSelection(.enabled)
                if replyTest.test?.replyFormat == true {
                    Text("Mac reply test: \(replyTest.testStatus)").font(DeskTheme.small)
                }
            }
            if let reply = push.reply {
                Text(reply.aps.alert.body).textSelection(.enabled)
                Text("Reply sent by Trio: \(Date(timeIntervalSince1970: reply.timestamp).formatted())")
                    .font(DeskTheme.small).foregroundStyle(DeskTheme.muted)
                Text("This reply may relate to another request. Completed insulin delivery is not verified.")
                    .font(DeskTheme.small).foregroundStyle(DeskTheme.warning)
            }
        }.padding(24).frame(maxWidth: .infinity, alignment: .leading).deskSurface()
            .task { await control.enter(); await push.recoverDeliveredReplies() }
            .onChange(of: control.latestAttempt?.id) { _, _ in checkedPhone = false }
            .sheet(item: $review, onDismiss: { control.cancelReview() }) { draft in
                VStack(alignment: .leading, spacing: 18) {
                    Text("Review bolus").font(DeskTheme.title)
                    Text("\(NSDecimalNumber(decimal: draft.units).stringValue) U").font(DeskTheme.number)
                    Text("Target: \(draft.bundleID)").font(DeskTheme.code)
                    Text("Device fingerprint: \(draft.targetFingerprint.suffix(12))").font(DeskTheme.code)
                    Text("This can deliver insulin. The next step requires your Mac password or Touch ID. The request is sent once; no automatic resend or remote cancellation is available.")
                    Text("The encrypted request also contains the Mac’s saved APNs return key so stock Trio can send replies.").font(DeskTheme.small).foregroundStyle(DeskTheme.muted)
                    HStack {
                        Button("Cancel") { control.cancelReview(); review = nil }.keyboardShortcut(.cancelAction).disabled(control.busy)
                        Spacer()
                        Button("Authenticate and send \(NSDecimalNumber(decimal: draft.units).stringValue) U", role: .destructive) {
                            Task { await control.submit(draft, app: app); review = nil }
                        }.disabled(control.busy)
                    }
                }.padding(28).frame(width: 520)
            }
    }
    private func submissionLabel(_ state: StockBolusAttempt.Submission) -> String {
        switch state {
        case .attempting: "Submission was interrupted; delivery is unknown."
        case .acceptedByApple: "Accepted by Apple; insulin delivery is unverified."
        case .rejectedByApple: "Not accepted by Apple; phone review is required before another request."
        case .unknown: "Connection outcome unknown; insulin delivery is unverified."
        }
    }
}

private struct ResponseHistoryPanel: View {
    @EnvironmentObject var model: AppModel
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Response history").font(DeskTheme.section)
                Spacer()
                Button(model.historyRefreshing ? "Checking…" : "Check history") { Task { await model.refreshResponseHistory() } }
                    .disabled(model.demo || model.historyRefreshing)
            }
            Text("Recover saved Trio responses from your existing Nightscout server. Requires the separate, opt-in Trio history patch.")
                .font(DeskTheme.label).foregroundStyle(DeskTheme.muted)
            if model.demo {
                Text("Connect Nightscout in Connection settings first.").font(DeskTheme.label)
            } else {
                SecureField("Trio remote-control shared secret", text: $model.historySharedSecret).textFieldStyle(.roundedBorder)
                    .accessibilityLabel("Trio history shared secret")
                Text("Used to decrypt and verify history. Saved separately in this Mac’s Keychain.").font(DeskTheme.small).foregroundStyle(DeskTheme.muted)
                HStack {
                    Button("Save history secret") { Task { await model.saveHistorySecret() } }
                        .disabled(model.historySharedSecret.isEmpty || model.historyRefreshing)
                    if model.historyPaired { Button("Forget history secret and cache") { model.forgetHistorySecret() }.disabled(model.historyRefreshing) }
                }
            }
            Text(model.historyMessage).font(DeskTheme.label)
            if let synced = model.historyLastSync {
                Text("Last checked: \(synced.formatted())").font(DeskTheme.small).foregroundStyle(DeskTheme.muted)
            }
            ForEach(model.historyEvents.prefix(20)) { event in
                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Text(event.kind == .synthetic ? "History connection test" : event.reply.commandType.replacingOccurrences(of: "_", with: " ").capitalized).font(DeskTheme.label)
                        Spacer()
                        Text(Date(timeIntervalSince1970: event.recordedAt).formatted()).font(DeskTheme.small).foregroundStyle(DeskTheme.muted)
                    }
                    Text(event.reply.aps.alert.body).textSelection(.enabled)
                    Text(event.kind == .synthetic ? "Synthetic history test; no command was executed." : event.reply.interpretation)
                        .font(DeskTheme.small).foregroundStyle(event.kind == .synthetic ? DeskTheme.muted : DeskTheme.warning)
                }.padding(.vertical, 8)
                Divider()
            }
            Text(model.historyPaired
                 ? "Records are verified with the paired secret. Legacy replies do not identify an original command or verify completed insulin delivery. The 20 newest cached responses are shown."
                 : "Pair history to verify saved responses. These advisory replies cannot verify completed insulin delivery.")
                .font(DeskTheme.small).foregroundStyle(DeskTheme.muted)
        }
    }
}

private extension View {
    func deskSurface() -> some View {
        self.background(DeskTheme.surface, in: RoundedRectangle(cornerRadius: DeskTheme.corner))
    }
}

private extension Treatment {
    var timeLabel: String {
        guard let raw = created_at else { return "Time unavailable" }
        let fractional = ISO8601DateFormatter()
        fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        guard let date = fractional.date(from: raw) ?? ISO8601DateFormatter().date(from: raw) else { return "Time unavailable" }
        return date.formatted(.dateTime.month(.abbreviated).day().hour().minute())
    }
}
