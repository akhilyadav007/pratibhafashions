# Pratibha Fashions

Rails 8 app for a fashion design school in Bhopal: a landing page selling a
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

smtp:
  user_name: yourbusiness@gmail.com
  password: an-app-password           # Google Account -> Security -> App Passwords, not the account password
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

## Deploying

Deploy is via [Kamal](https://kamal-deploy.org) (`config/deploy.yml`), Rails
8's own tool — it builds the Docker image, pushes it to a registry, SSHes
into the VPS, and swaps the container over with zero downtime, including a
free Let's Encrypt SSL cert. Once the one-time setup below is done, every
future deploy is:

```
bin/kamal deploy
```

**One-time setup, before the first deploy:**

1. **Get a VPS.** Any provider works (DigitalOcean, Hetzner, etc). Note its
   IP address.
2. **Point DNS at it.** In GoDaddy's DNS panel for pratibhafashions.in, add
   an A record for `@` (and `www` if wanted) pointing at the VPS IP.
3. **Pick a container registry** — Docker Hub is simplest. Create a
   repository and an access token (not your account password).
4. **Fill in the placeholders** in `config/deploy.yml`:
   - `image`: `your-dockerhub-username/pratibha-fashions`
   - `servers.web` and `servers.job`: the VPS IP, twice
   - `registry.username`: your registry username
   - `accessories.db.host`: the same VPS IP
5. **Set secrets** — export these in your shell before running Kamal (or
   put them in `.kamal/secrets` via one of its other adapters):
   ```
   export KAMAL_REGISTRY_PASSWORD=<your registry access token>
   export PRATIBHA_DATABASE_PASSWORD=<pick a strong password — this becomes the production DB password>
   ```
   `RAILS_MASTER_KEY` is read automatically from `config/master.key`,
   which must exist locally (it's gitignored, so this repo alone doesn't
   have it on a fresh clone — copy it from wherever it's currently kept).
6. **First deploy:**
   ```
   bin/kamal setup
   ```
   This provisions Docker on the VPS, starts the Postgres accessory, builds
   and pushes the image, and boots the app. Every deploy after this is just
   `bin/kamal deploy`.

Real Razorpay live keys, the WhatsApp production number, and
`config.action_mailer.default_url_options` already point at
`pratibhafashions.in` (see `config/environments/production.rb`) — no code
changes needed once the above is filled in.

## Go-live checklist

Things that are deliberately unfinished, stubbed, or placeholder until
someone (Pratibha or whoever's launching this) makes a call or supplies a
real value:

- [x] **Admin password** — set to a real value 2026-09-17 (both credentials
      and the existing dev admin record). Note for whoever deploys: a
      *new* production database's `db/seed` will pick this up automatically
      since it's a fresh record, but if an admin record already exists
      (e.g. this same dev DB reused), seeding alone won't change an
      existing password — update it directly, same as was done here.
- [x] **Refund policy** — decided 2026-09-17: strict, no refunds, no
      exceptions. Copy is live on the page (registration section's "Good
      to know" aside).
- [x] **Instagram handle** — confirmed 2026-09-19: `@pratibha_fashion`, live in
      the footer (changed from the earlier `@pratibha9934`).
- [ ] **Razorpay live keys.** User has live keys in hand, swapping in once
      other pieces are ready. Swap the `razorpay:` credentials block from
      `rzp_test_...` to `rzp_live_...` and re-check auto-capture is ON
      (Dashboard → Settings → Payment Capture) — an authorized-but-uncaptured
      payment isn't in Pratibha's account and gets auto-refunded.
- [ ] **Razorpay webhook.** Point Dashboard → Settings → Webhooks at
      `https://pratibhafashions.in/webhooks/razorpay` (domain registered on
      GoDaddy, DNS not pointed anywhere yet as of this commit), subscribed
      to `payment.captured`, using the same `webhook_secret` that's in
      credentials.
- [ ] **WhatsApp receipts to students.** Code is built and proven working
      end-to-end 2026-09-17 (`WhatsappClient`, `WhatsappReceiptSender`,
      `SendWhatsappReceiptJob`, wired into `Registration#mark_paid!`) — a
      real message was sent and received using Meta's built-in
      `hello_world` template via Meta's *test* number. Three things stand
      between that and real production use:
      1. **The real number, +91 9203279871, is still stuck** behind an
         "Account restricted" error hit during setup — never confirmed
         resolved. That's the number that actually needs to go live (it's
         already had WhatsApp uninstalled from it specifically for this).
         Check Business Support Home on the Meta Business Portfolio
         ("Pratibha Fashions") for the current status.
      2. **The current credentials are the test setup, not production**:
         phone_number_id `1320783904452741` (Meta's test number, can only
         message pre-approved test recipients, not real students) and a
         token from the "opt in to WhatsApp accounts" consent flow, which
         is likely short-lived. Production needs the real number's
         phone_number_id plus a permanent token generated via a System
         User (Business Settings → Users → System Users → Generate Token,
         permissions `whatsapp_business_messaging` +
         `whatsapp_business_management`) — this was started but not
         finished during setup (got sidetracked onto the test-number path
         instead, which is what got proven working).
      3. **The `registration_receipt` template still needs Meta's
         approval** — testing so far only used Meta's pre-approved
         `hello_world`, not this app's real template. Submit with:
         - Category: **Utility**
         - **Header: Document** (this is what carries the PDF receipt —
           `ReceiptPdf` renders it, `ReceiptsController` serves it at
           `/receipts/:receipt`, and `WhatsappReceiptSender` passes that
           URL as the header's document link)
         - Body — Meta's template editor now requires **named**
           placeholders (`{{student_name}}`, not `{{1}}`); these exact
           names must match `WhatsappReceiptSender`'s `params` keys:

         > Namaste {{student_name}}, aapka payment verify ho gaya —
         > seat book ho gayi hai! Receipt: {{receipt_code}}. Amount
         > paid: {{amount_paid}}. Balance on first class:
         > {{balance_due}}. Batch slot: {{batch_slot}}. Sawaal ho toh
         > 88391 64902 par call kijiye. — Pratibha Fashions

      Meta Business Verification itself is **not required** at this
      volume — an unverified account can message up to 250 unique numbers
      per rolling 24 hours, well above a 50-seat batch (though it was
      submitted anyway during setup, using GSTIN, and was last seen "In
      review" — fine either way).
- [ ] **WhatsApp/SMS notifications *to Pratibha*.** Separate from the
      student-facing receipt above — `PratibhaNotifier` (used by
      `NotifyPratibhaJob`, which fires alongside the receipt) still just
      logs to stdout. If she wants a phone alert rather than checking the
      admin panel or email, swap the adapter in
      `config/initializers/notifier.rb` the same way.
- [x] **Outbound email** — configured 2026-09-17: Gmail SMTP relay via
      an App Password (not the account password), sending account
      `pratibhafashions.in@gmail.com`. Verified with a real delivered
      test email, not just "no error raised." `ApplicationMailer`'s
      `from:` matches that account exactly, since Gmail rejects/rewrites
      a mismatched from address on a plain (non-Workspace) account. If
      Pratibha later gets real `@pratibhafashions.in` email hosting
      (GoDaddy or Google Workspace), this can move off Gmail's relay —
      not necessary for it to work today.
- [ ] **Studio address.** The footer still literally says "Studio address
      here" — that string is in the original design file too, never
      supplied. Needs Pratibha's real address. Also needed for Meta
      Business Verification's business-info fields.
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
- [ ] **Deploy target.** Domain is decided — **pratibhafashions.in**,
      registered on GoDaddy — but as of 2026-09-17 it has no DNS records
      pointed anywhere, and nothing here has ever run outside
      `localhost:3099`. `Dockerfile` and `config/deploy.yml` (Kamal) exist
      now — see **Deploying** below — but still need a real VPS IP and
      registry credentials filled in, and GoDaddy's DNS panel needs an A
      record added pointing the domain at that VPS.
- [ ] **`RAILS_MASTER_KEY`.** `config/master.key` is gitignored, as it
      should be — the production host needs it supplied out-of-band (an
      environment variable, a secrets manager, however it's deployed), or
      nothing above that depends on credentials will work.
