import SwiftUI

/// Plain-language answers behind every (i) in the app. The website uses the same words.
enum Explain: String, Identifiable, CaseIterable {
    case extras, connector, rush, membership, cancel, changes, checkpoints, payments, lateness, handoff, calls, recording, revenueShare, founding, requestStages, quoteGuide, team, talk

    var id: String { rawValue }

    var title: String {
        switch self {
        case .extras: "Extra features and screens"
        case .connector: "The Claude connector"
        case .rush: "Rush build"
        case .membership: "Your monthly plan"
        case .cancel: "Cancelling your plan"
        case .changes: "Asking for changes"
        case .checkpoints: "Checkpoints and approvals"
        case .payments: "How payments work"
        case .lateness: "If a payment is late"
        case .handoff: "Handoff"
        case .calls: "Calls with the studio"
        case .recording: "Recording and notes"
        case .revenueShare: "Revenue share"
        case .founding: "Founding client price"
        case .requestStages: "Request stages"
        case .quoteGuide: "Pricing a quote"
        case .team: "Your team"
        case .talk: "Messages or calls"
        }
    }

    /// Short paragraphs, then optional bullet points.
    var paragraphs: [String] {
        switch self {
        case .extras: [
            "Your proposal lists exactly what's included. Anything not on that list is an extra.",
            "A screen is a new page with its own layout, like a size guide, an FAQ, or an About page. A feature is something new the app can do, like a wishlist, reviews, loyalty points, or booking.",
            "You send a change request in the app, we reply with a price and how many days it adds, and nothing is built or charged until you tap Approve.",
        ]
        case .connector: [
            "The connector lets you and your staff ask Claude about your own app in plain English.",
            "Claude can read everything in your app, but it asks you before changing anything your customers see, it never deletes anything, and every change it makes is logged so you can see or undo it.",
            "It's +$49 a month on the Web App and Shop App plans, and included with a Custom App. You'll need your own Claude plan to use it.",
        ]
        case .rush: [
            "We start within 3 business days and your project goes to the front of the line, so it launches about a third sooner. A 6-week build becomes about 4 weeks.",
            "It costs 25% more on the setup price. The monthly plan doesn't change.",
            "It only works if you reply to designs and test builds within 1 business day. Apple's App Store review (usually 1 to 3 days) is outside our control and can't be rushed.",
        ]
        case .membership: [
            "Your monthly plan starts at launch and keeps your app running and up to date for as long as you're on it. It's upkeep, not open-ended new work.",
            "New features, new screens, and redesigns are extras, priced up front when you ask for them.",
        ]
        case .cancel: [
            "After your 3-month minimum, you can cancel anytime in the app: My project, Plan, Cancel plan. No call or email needed.",
            "Cancelling takes effect at the end of the month you've already paid for, so you're never charged again after that.",
            "The app and your data stay yours. We hand over the code and help you move hosting within 30 days. After that the parts we host (like your database and notifications) are turned off.",
        ]
        case .changes: [
            "Send any idea, question, or change from your project, even small ones. We reply with one of three answers:",
        ]
        case .checkpoints: [
            "Each checkpoint is a step you can see: designs, a test build on your phone, App Store review, launch.",
            "When one needs you, you'll get a notification. Tap Approve if it's right, or Request changes and tell us what to fix. Your answer is saved with the date, so we always build what you approved.",
        ]
        case .payments: [
            "Setup is paid in two halves: half to start, half when your app is ready to launch. Extras you approve are billed when they're done. The monthly plan starts at launch and renews automatically on the same day each month.",
            "Payments go through Stripe by card or bank transfer, with an emailed receipt. We never see or store your card number.",
            "Every payment here shows what it paid for and what's next, so there are no surprise charges.",
        ]
        case .lateness: [
            "We'll remind you before anything is due and again if it's missed. If a payment is more than 7 days late, work pauses until it's paid. If the monthly plan is more than 14 days late, updates and hosting pause after a written notice.",
            "Your app's code and the App Store handoff transfer to you once everything is paid in full.",
        ]
        case .handoff: [
            "Handoff happens once your final payment clears.",
        ]
        case .calls: [
            "Book a call from your project in times the studio has open. Pick FaceTime, a phone call, Google Meet, or in person. You can cancel up to the start time.",
        ]
        case .recording: [
            "With everyone's OK, calls can be recorded so nothing gets lost. The recording is turned into a transcript on the studio's phone, then Claude writes a short summary with decisions and to-dos. You see the summary in your project.",
            "We always ask everyone on the call before recording, and the app won't record until that's confirmed. Some states require everyone's consent, so we ask every time.",
        ]
        case .revenueShare: [
            "On the Growth Partner option, part of the setup price is paid as a share of the app's own sales instead of up front.",
            "For a Shopify app, it's the orders placed in the app's own sales channel, after refunds, discounts, tax and shipping, read by a small private app you approve. For in-app purchases, it's the sales in your Apple reports, which you share with us as read-only. It's billed monthly to the card on file and stops at the cap in your agreement.",
        ]
        case .founding: [
            "Our first 5 clients get 20% off setup in exchange for letting us show the app as a case study.",
        ]
        case .requestStages: [
            "The stage is your own label for where a request stands. It never sends anything by itself.",
            "It decides which list the request sits in, what shows on Today, and the small progress line the client sees on their side. Replying, sending a quote, and starting the project move it for you, so most of the time you won't tap these at all.",
        ]
        case .quoteGuide: [
            "Start from the package that fits, then add a size for each thing they asked for that the package doesn't include. The numbers below update as you go.",
            "Price the result for their business, not your hours. A rewards page that brings customers back is worth the same to them whether it took you a day or a week. Hours only matter as a floor, so you never work for less than $95 an hour.",
        ]
        case .team: [
            "Add the people who help run the business, like a manager or a partner. Everyone on the team sees the project, messages, files, and calls, and gets the same notifications.",
            "Owners can also approve designs and prices, sign, and change or cancel the plan. Staff can do everything else, and can ask an owner to approve.",
        ]
        case .talk: [
            "Calls are always optional, including the first one. Everything, from your first question to launch, can happen in writing here in the app.",
            "If you'd like a call, book one in times that work for you. If you'd rather not, choose Messages only and we'll never ask.",
        ]
        }
    }

    var bullets: [String] {
        switch self {
        case .extras: [
            "Small, $500: one new screen with no new data. A size guide, FAQ, or About page.",
            "Medium, $1,000: saves data or connects to your store. A wishlist, reviews, or a quiz.",
            "Large, from $2,000: accounts, payments, or another company's service. Booking, loyalty points, memberships.",
            "Anything that doesn't fit a size is $95 an hour, quoted before we start.",
        ]
        case .connector: [
            "\"How many orders came from the app this week?\"",
            "\"Change the home banner to the holiday sale.\"",
            "\"Draft a push notification for Friday's drop.\"",
        ]
        case .membership: [
            "Hosting for the parts we run (database, sign-in, notifications)",
            "Updates for each new iPhone version and Apple rule change",
            "Bug fixes and security updates",
            "A monthly report of what we fixed, updated, and checked",
            "Small tweaks each month: 30 minutes on Web App, 1 hour on Shop App, 2 hours on Custom App (text, photos, colors, small layout changes). Unused time doesn't roll over.",
            "Replies within 1 business day, and same-day for anything that breaks the app",
            "3-month minimum, then month to month. Cancel in the app.",
        ]
        case .changes: [
            "Covered: it fits your plan's monthly tweak time, so we just do it.",
            "Extra: we send a price and how many days it adds. Nothing happens until you tap Approve.",
            "Not now: we explain why, like when something would break an Apple rule.",
        ]
        case .handoff: [
            "Your code moves to your own GitHub account",
            "We confirm the app and listing are under your Apple developer account",
            "Logins are shared through a password manager, never in chat",
            "A short walkthrough video of how everything works",
            "A 30-day bug warranty starts, then your monthly plan takes over",
        ]
        case .calls: [
            "Calls are 15 to 60 minutes",
            "Book at least a day ahead, up to 3 weeks out",
            "You'll get a reminder before the call",
        ]
        case .requestStages: [
            "New: just came in. Shows on Today. Client sees \"We got it\".",
            "Replied: you've answered once. Set for you when you reply.",
            "Talking: you're working out details, by message or call.",
            "Quoted: they have a price. Set for you when you send a quote, and they see it.",
            "Won: they said yes. Set for you by Start project.",
            "Lost: they passed. Moves out of Open, counts in your win rate.",
            "Spam: hidden everywhere and not counted.",
        ]
        case .quoteGuide: [
            "Web App $1,500, Shop App $3,500, Custom App from $7,500",
            "Small extra $500: a screen with no new data (FAQ, size guide)",
            "Medium extra $1,000: saves data or talks to their store (wishlist, reviews, quiz)",
            "Large extra from $2,000: accounts, payments, or another service (booking, loyalty)",
            "Rush +25%, founding client −20%, both on setup only",
            "If the total is far above their budget, offer a smaller first version and list the rest as later extras",
        ]
        case .team: [
            "Up to 10 people per project",
            "Owners: approve, sign, pay, change or cancel the plan, invite people",
            "Staff: see everything, message, upload files, tick their checklist items, ask for changes, book calls",
        ]
        default: []
        }
    }

    /// The tweak time included each month, in minutes, by package.
    static func tweakMinutes(_ package: String?) -> Int {
        switch package {
        case "Shop App": 60
        case "Custom App": 120
        default: 30
        }
    }
}

/// The (i) next to anything that might be unclear.
struct InfoButton: View {
    let topic: Explain
    @State private var open = false

    var body: some View {
        Button { open = true } label: {
            Image(systemName: "info.circle").font(.system(size: 15, weight: .regular)).foregroundStyle(Theme.graphite)
                .padding(4).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("About \(topic.title)")
        .sheet(isPresented: $open) { ExplainSheet(topic: topic).presentationDetents([.medium, .large]) }
    }
}

struct ExplainSheet: View {
    let topic: Explain
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                ExplainBody(topic: topic).padding(20)
            }
            .linenScreen()
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }
}

struct ExplainBody: View {
    let topic: Explain
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle(upright: "", italic: topic.title, size: 30)
            ForEach(topic.paragraphs, id: \.self) { Text($0).font(Theme.sans(15)).fixedSize(horizontal: false, vertical: true) }
            if !topic.bullets.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(topic.bullets, id: \.self) { b in
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Circle().fill(Theme.ink).frame(width: 5, height: 5).offset(y: -2)
                            Text(b).font(Theme.sans(14)).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .card()
            }
        }
    }
}

/// A label with an (i) after it.
struct LabelWithInfo: View {
    let text: String
    let topic: Explain
    var font: Font = Theme.sans(15, weight: .semibold)
    var body: some View {
        HStack(spacing: 2) {
            Text(text).font(font)
            InfoButton(topic: topic)
        }
    }
}
