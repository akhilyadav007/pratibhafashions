# SPEC — Pratibha Fashion Designing

Build a Rails application for **Pratibha Fashion Designing**, a fashion design
school in Indore run by Pratibha Yadav. It sells one product: a 3-month course,
₹10,000, November batch, 50 seats, Monday to Thursday.

The site takes course registrations with online payment, collects faculty
applications, and gives the owner a private admin panel to see and print who
has registered.

`index.html` in this directory is a complete, working static design. **Port it, don't redesign it.** Lift the CSS as-is into the asset
pipeline, split the markup into partials, and keep the wine/gold palette, the
Bodoni Moda + Jost typefaces (embedded as base64 in the file — extract them to
`app/assets/fonts` and serve them with `@font-face`), and the CSS fabric
textures. If something in my spec below contradicts the design file, ask me
rather than guessing.

## Stack

- Rails 8, PostgreSQL, Hotwire (Turbo + Stimulus), Propshaft
- No CSS framework. The design is hand-written CSS, keep it that way.
- `razorpay` gem for payments
- Minitest for tests
- Deploy target is a single small VPS, so keep it boring — no Redis unless
  something genuinely needs it, Solid Queue for background jobs

## Data model

**Registration** — a person joining the 3-month course. This is the only
paying entity. There is no student login, profile or account — just a row.
`name, phone, city, experience_level, preferred_slot, amount_paise,
status (pending/paid/failed/cancelled), razorpay_order_id, razorpay_payment_id,
receipt, notes, timestamps`. Unique index on `razorpay_order_id` and `receipt`.
Phone stored as 10 digits, no formatting.

**StaffApplication** — someone applying to WORK FOR Pratibha: tailor, master
cutter, embroidery karigar, assistant designer, boutique help, or an instructor
for the course. Not a course joiner, not a paying party, no account.
`name, phone, email, city, role, years_experience, current_work, skills,
expected_salary, portfolio_url, about, status (new/shortlisted/rejected/hired),
timestamps`. `role` is a select — keep the list in one constant so Pratibha can
change it later without a migration.

**AdminUser** — Pratibha and anyone she trusts. `email, password_digest, name`.
Use `has_secure_password`, seed one account from credentials. No public signup
route, ever.

**Batch** (optional but preferred) — `name, starts_on, seat_limit, fees_paise,
booking_paise, active`. Registrations belong to a batch. This means next year's
batch doesn't need a code change. If you think it over-complicates v1, say so
and I'll decide.

## Public site

Single landing page at `/`, sections in this order, matching the design file:
hero → fee strip → three-month curriculum → who it's for → inside the studio →
Pratibha Yadav (bio, awards, credentials) → selected work gallery →
registration → footer.

Photos live in `app/assets/images`. Extract them from the base64 in the design
file. They are real photographs of real people — serve them at sensible sizes
with `srcset`, don't ship 3MB to a phone on 4G.

## Course registration — the payment flow

Three steps in one card, no page reloads. Use a Stimulus controller.

**Step 1 — details.** Name, phone, city, experience level, preferred slot.
No account is created. The phone number is the identity.
Client-side check for a 10-digit phone before advancing; server validates again.

**Step 2 — payment.** Show the ₹10,000 / ₹2,000 now / ₹8,000 on first class
breakdown, then a "Pay ₹2,000 securely" button that opens Razorpay Standard
Checkout.

**Step 3 — confirmed.** Show the receipt number and what to bring.

Payment rules, all non-negotiable:

1. The order is created **server-side** via the Razorpay Orders API. A payment
   without an `order_id` cannot be captured and Razorpay auto-refunds it.
2. **The amount never comes from the request body.** It is read from the batch
   or a server constant. Otherwise someone pays ₹1 and books a seat.
3. After checkout, the signature is verified **on the server** using the
   `order_id` from our own database — not the `razorpay_order_id` the browser
   sent back. A mismatch means tampering: mark failed, do not fulfil, do not
   retry.
4. Then fetch the payment from Razorpay and confirm `status == "captured"` and
   the amount matches before marking the registration paid.
5. Implement the `payment.captured` webhook with signature verification. The
   browser call can be lost to a dropped connection; the webhook is what stops
   a paid student having no seat. Make it idempotent — it will fire twice.
6. `key_secret` and `webhook_secret` go in Rails credentials. Never in JS,
   never in the repo.
7. Block registration when paid registrations reach the seat limit, and show
   a clear "batch full" state rather than a 500.

`razorpay-backend-rails.md` in this directory has working controller and webhook code for this.
Use it as the starting point; improve it where you see a problem.

When a payment succeeds: email the registrant a receipt, and notify Pratibha on
WhatsApp or SMS at 8839164902. Put the notification behind an adapter so the
provider can be swapped — leave it logging to stdout in development.

## Staff application form

Separate page at `/work-with-us`, linked from the footer only, never from the
main nav or the hero. This is a hiring form for people who want to work in her
studio — it must not be confused with course registration, so the copy should
say plainly: *"Course join karna hai? Registration yahan hai"* with a link
back, and carry no seat-scarcity or fee language at all.

Collects details only. No payment, no account, no login. On submit: thank-you
state, email to Pratibha, row in the admin panel.

Add a honeypot field and simple rate limiting. This form will get bot spam.

## Admin panel

Mounted at `/admin`, behind session auth. Pratibha is not technical — this must
be obvious without instructions, and it must work on a phone.

**Dashboard.** Seats sold vs 50 as a plain number and bar. Money collected.
Registrations in the last 7 days. New staff applications.

**Registrations list** (course joiners). Table: name, phone (tap to call, tap to WhatsApp),
city, slot, status, paid date, receipt. Search by name or phone. Filter by
status and slot. Sort by date. Paginate at 50.

**Registration detail.** Everything about one registrant, the Razorpay payment id
linked to the Razorpay dashboard, and a notes field she can type into — she
will use this for "paid balance in cash on 12th".

**Print.** This is the feature she actually asked for, so do it properly:
- Print one registrant's details as a clean A4 sheet — letterhead, all fields,
  payment status, space for a signature.
- Print the whole batch as a class roster — name, phone, slot, balance due,
  with blank attendance columns.
- Use a real `@media print` stylesheet: white background, no nav, no buttons,
  black text, page breaks that don't split a row. Do not screenshot or generate
  a PDF server-side; browser print is enough and always works.

**CSV export** of both tables.

**Manual entry.** She fills seats by phone too. Let her add a registration by
hand and mark it paid offline, so the seat count stays honest.

**Staff applications.** A clearly separate section from registrations — she
should never mix up a job applicant with someone who paid ₹2,000. List, detail,
filter by role, and status change between new/shortlisted/rejected/hired.
Printable too: one applicant per sheet for interviews.

## Non-negotiables

- Signature verification on the server before any seat is confirmed
- Amount determined server-side
- Idempotent webhook
- No secrets in the repo or in JavaScript
- Admin routes unreachable without a session — test this
- Works on a 390px phone screen; Pratibha will use the admin panel on her phone
- Hindi-English mixed copy on the public site stays exactly as written in the
  design file. Do not "correct" it to formal English.

## Tests I want

Model validations; the full payment flow with a stubbed Razorpay; a forged
signature is rejected; a replayed webhook doesn't double-book or double-notify;
registration is blocked when the batch is full; admin routes redirect to login
when signed out.

## How to work

Start by reading `index.html` and telling me your plan and anything in
this spec you think is wrong or ambiguous. Then build in this order, and stop
after each for me to look:

1. Models, migrations, seeds, admin auth
2. Public landing page ported from the design
3. Registration flow with Razorpay in test mode
4. Staff application form
5. Admin panel and print views
6. Tests and a README with a go-live checklist

Don't scaffold what I didn't ask for. No user accounts for students, no
newsletter, no blog, no analytics, no cookie banner. If you find yourself
adding a gem, tell me why first.

## Things to ask me before you need them

- Razorpay test key id and secret
- Studio address for the footer
- Her Instagram handle and whether she wants it linked
- Refund policy for the ₹2,000 if a student drops out — this needs to be on the
  page before launch
- Whether the ₹8,000 balance should also be payable online later
