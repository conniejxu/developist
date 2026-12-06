# The Developist for iPhone

The studio's native app: anyone can browse apps we've made, see packages, price an estimate, and send a request.
Clients sign in with an email code to see their proposal, sign the agreement, pay, work through the checklist,
upload brand files, and message the studio. Studio accounts (developist_admins) also get Requests, the Projects
board, and editing for every project.

## Open it
Double-click `Developist.xcodeproj` (Xcode 16 or later). Team BTCR46B9M8, bundle id `com.conniexu.developist`.
Folders are synced, so new files under `Developist/App` show up on their own.

## What's in it
- `App/API.swift`: small Supabase client (auth by email code, REST, storage, the developist-request function). No packages.
- `App/Catalog.swift`: packages, add-ons, quote math, portfolio, request choices, starter checklist, agreement text.
  These mirror site/index.html and site/admin.html, so change prices in all three places.
- `App/ProjectStore.swift`: one project room (project, tasks, messages, files) and every action on it.
- `App/Views/`: Explore (portfolio, packages, how it works), Estimate, Request form, Sign in, My project (client),
  Project room (proposal and agreement with PDF copy, payments, checklist, files, messages), Studio (requests inbox with
  quote builder and Start project, projects board with totals, project editor), Account (studio mode switch, delete).
- `backend/app.sql`: push devices table and `developist_register_device`, plus `developist_delete_me`. Additive only.

## Uses what's already live
developist_requests, developist_projects, developist_tasks, developist_messages, the private "developist" bucket,
developist_sign_agreement, developist_toggle_task, is_developist_admin, and the developist-request function
(form posts and the "notify" emails to the studio). The website, admin.html and portal.html keep working alongside.

## Before TestFlight
1. Run `backend/app.sql` in Supabase "Connie Apps" (needs Connie's OK). Until then push tokens and Delete account
   quietly fail; Delete account shows an email fallback.
2. App Store Connect: create the app with bundle id com.conniexu.developist (Push Notifications capability on).
3. Privacy and terms pages at thedevelopist.com/privacy.html and /terms.html (the Account tab links there).
4. App Review demo account: an email/password user with a sample project (the sign-in screen has "Sign in with a password").

## Later (1.1, after the LLC, EIN and Stripe)
Push sends from the function (APNs key), Stripe invoices with a webhook that marks payments paid, brand kit and links vault,
change requests, subcontractor partners.
