# Pratibha Fashion Designing

Rails 8 app for a fashion design school in Indore: a landing page selling a
3-month course with online registration (Razorpay), a staff hiring form, and
a private admin panel for the owner (Pratibha) to manage both.

See `SPEC.md` for the original brief. `index.html`, `styles.css`, `app.js`,
and `razorpay-backend-rails.md` at the repo root are the original design/spec
reference files this app was built from — kept for future diffing, not part
of the running app.

## Stack

- Rails 8.1, PostgreSQL, Propshaft, Hotwire (Turbo + Stimulus via importmap)
- Hand-written CSS, no frontend framework
- `razorpay` gem for payments; Solid Queue for background jobs (mailer
  deliveries, the WhatsApp/SMS notifier); Solid Cache
- Minitest, no system-test browser

Two gems are pinned below their latest majors for reasons that have nothing
to do with this app — see the comments in the `Gemfile`:
- `json` — 3.x made `JSON.parse` keyword-only, which breaks this Rails
  version's session handling on every request.
- `minitest` — 6.x removed `minitest/mock` (`Object#stub`) with no
  replacement in core, and the test suite depends on it to stub Razorpay's
  API instead of calling the real service.

## Local setup

```
bundle install
bin/rails db:prepare      # creates + migrates + seeds pratibha_development
bin/rails server -p 3099
```

Seeding creates the November batch and one admin account, both read from
Rails credentials (`bin/rails credentials:edit`):

```yaml
admin:
  email: pratibha@example.com
  password: a-real-password        # placeholder ships as change-me-before-launch-123

razorpay:
  key_id: rzp_test_xxxxxxxxxxxx
  key_secret: xxxxxxxxxxxxxxxxxxxxxxxx
  webhook_secret: pick-a-long-random-string

whatsapp:
  phone_number_id: "123456789012345"  # from Meta, not the phone number itself
  access_token: "EAAxxxxxxxxxxxxx"    # a permanent System User token
```

Without a `razorpay` block, the app still boots and the landing page still
works — only the "Pay ₹2,000 securely" step fails (cleanly, with the Hindi
error text) until real keys are added. Same for `whatsapp` — without it,
`WhatsappClient` logs what it would have sent and returns instead of
raising, so a paid registration never fails or gets stuck because WhatsApp
isn't configured yet.

## Tests

```
bin/rails test
```

Covers model validations; the full payment flow (order create → verify)
against a stubbed Razorpay, never the real API; a forged payment signature
and a forged webhook signature both rejected; a replayed webhook is
idempotent (doesn't double-book or double-notify); registration is blocked
once the batch is full; every admin route redirects to login when signed
out; the staff-application honeypot and both rate limiters.

## Go-live checklist

Things that are deliberately unfinished, stubbed, or placeholder until
someone (Pratibha or whoever's launching this) makes a call or supplies a
real value:

- [ ] **Razorpay live keys.** Swap the `razorpay:` credentials block from
      `rzp_test_...` to `rzp_live_...` and re-check auto-capture is ON
      (Dashboard → Settings → Payment Capture) — an authorized-but-uncaptured
      payment isn't in Pratibha's account and gets auto-refunded.
- [ ] **Razorpay webhook.** Point Dashboard → Settings → Webhooks at
      `https://<realdomain>/webhooks/razorpay`, subscribed to
      `payment.captured`, using the same `webhook_secret` that's in
      credentials.
- [ ] **Admin password.** Still the seeded placeholder
      (`change-me-before-launch-123`) unless someone's already changed it.
      `db/seeds.rb` refuses to run in production while it detects this
      exact placeholder — that's a deliberate guard, not a bug, so seeding
      will hard-fail until a real password is set via
      `bin/rails credentials:edit`.
- [ ] **Refund policy.** SPEC.md calls this out explicitly: *"this needs to
      be on the page before launch"* — the ₹2,000 refund policy for a
      student who drops out isn't written anywhere yet, on the page or off
      it. This was never answered, so it was never built. Needs copy and a
      spot on the page (the registration section's "Good to know" aside is
      the natural place) before taking real payments.
- [ ] **WhatsApp receipts to students.** Code is built (`WhatsappClient`,
      `WhatsappReceiptSender`, `SendWhatsappReceiptJob`, wired into
      `Registration#mark_paid!`) and goes live the moment the `whatsapp:`
      credentials are added — nothing else to deploy. Three things still
      need doing on the WhatsApp/Meta side, independent of this codebase:
      1. Register a phone number for the WhatsApp Business API in Meta
         Business Manager. It cannot stay active on the regular WhatsApp
         app at the same time — using 8839164902 for this means giving up
         normal WhatsApp on that number, since it's already the number
         used for calls and personal chat everywhere else on the site. A
         second, dedicated number avoids that tradeoff.
      2. Submit this exact template for Meta's approval (category:
         Utility), since the code sends params in this order — changing
         the template's placeholder count or order needs a matching code
         change in `WhatsappReceiptSender`:

         > Namaste {{1}}, aapka payment verify ho gaya — seat book ho
         > gayi hai! Receipt: {{2}}. Amount paid: {{3}}. Balance on
         > first class: {{4}}. Batch slot: {{5}}. Sawaal ho toh 88391
         > 64902 par call kijiye. — Pratibha Fashion Designing

      3. Meta Business Verification is **not required** at this volume —
         an unverified account can message up to 250 unique numbers per
         rolling 24 hours, well above a 50-seat batch. Only worth doing
         later if usage grows past that.
- [ ] **WhatsApp/SMS notifications *to Pratibha*.** Separate from the
      student-facing receipt above — `PratibhaNotifier` (used by
      `NotifyPratibhaJob`, which fires alongside the receipt) still just
      logs to stdout. If she wants a phone alert rather than checking the
      admin panel or email, swap the adapter in
      `config/initializers/notifier.rb` the same way.
- [ ] **Outbound email.** `config/environments/production.rb`'s SMTP
      settings are still the commented-out Rails default — no real mailbox
      is configured. `ApplicationMailer`'s `from:` address
      (`no-reply@pratibhafashiondesigning.com`) is a placeholder domain
      too. Needs real SMTP credentials (via `bin/rails credentials:edit`)
      and a `from:` address that actually exists before registration
      receipts or staff-application notifications can deliver.
- [ ] **Studio address.** The footer still literally says "Studio address
      here" — that string is in the original design file too, never
      supplied. Needs Pratibha's real address.
- [ ] **Instagram handle.** `@pratibha_fashions` is linked in the footer
      but was never confirmed as correct or as something she wants public —
      SPEC.md flagged this as an open question that was never answered.
- [ ] **₹8,000 balance online.** Currently cash/offline-only on the first
      class, recorded via the admin panel's manual entry. SPEC.md asked
      whether this should also be payable online later — still open; no
      code assumes either answer, but building it means extending
      `Api::RegistrationsController` (or a new endpoint) to create a second
      Razorpay order against the same registration.
- [ ] **Gallery photos.** Five low-resolution photos (redgown, lehenga,
      pinkco, redset, teal) were cut from the "Selected work" gallery for
      being visibly soft next to the studio/award photos at any real screen
      density. They're still on disk, just unreferenced — swap in higher-res
      versions later if Pratibha wants that section back to 9 photos rather
      than 4.
- [ ] **Stray files in `app/assets/images/`.** A wildcard copy once dropped
      about 20 unrelated files in there (duplicates, screenshots, unrelated
      scans, other people's photos). `app/assets/images/.gitignore`
      allowlists only the filenames the app actually references, so none of
      them can get committed by accident — but if they're still sitting on
      disk, that's worth a manual cleanup pass.
- [ ] **Domain, HTTPS, deploy target.** Nothing here assumes a specific
      host. `config.action_mailer.default_url_options` and Razorpay's
      webhook URL both need the real domain once one exists.
- [ ] **`RAILS_MASTER_KEY`.** `config/master.key` is gitignored, as it
      should be — the production host needs it supplied out-of-band (an
      environment variable, a secrets manager, however it's deployed), or
      nothing above that depends on credentials will work.
