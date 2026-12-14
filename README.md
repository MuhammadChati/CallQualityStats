# CallProgress

**A personal coaching dashboard for telephone sales and customer-service advisors.**
Log a call in about 15 seconds, then see what's improving, where you're struggling, and how you're
tracking against your sales targets.

Built with Flutter Web. Runs in the browser, with optional cloud sync through Supabase.

> Independent project: **not** an official EE or BT application. Example packages and prices are illustrative.

![CallProgress overview dashboard](docs/screenshots/overview.png)

<sub>Screenshots show example data.</sub>

---

## Why it was built

Between **October 2025 and September 2026** I worked on a telephone sales and service team: about
20 shifts (roughly 150 hours) a month and 15 calls a day, each 30–45 minutes. The first months were
tough. From January, writing short reflection notes after calls and regular mentoring made a real
difference, and by the final quarter every sales measure but TV was above target:

| KPI | Target | Achieved (Jul–Sep 2026) |
|---|---|---|
| Mobile sales (per call) | 8% | **14%** |
| TV sales (per call) | 4% | 3.5% |
| Enrich (new vs previous monthly value) | 118% | **122%** |
| Recontracting (of eligible calls) | 30% | **36%** |
| Transactions per call | — | 0.7 |

Most call-centre dashboards only show whether you hit a number. CallProgress was built to show
*why*: what happened on each call, what was learned from it, and how that added up over time.

---

## App overview

### 🎯 Sales targets
The dashboard opens with your key sales measures, each shown against its target with an
**On target / Below target** badge, a progress bar, and the change since the previous period:

- **Mobile sales** and **TV sales** as a share of all calls
- **Enrich**: how the new monthly value compares with the customer's previous bill on recontracts
- **Recontracting**: the share of eligible customers who recontracted
- **Transactions per call**

Two trend charts plot them month by month against dashed target lines.

<details>
<summary>Light mode</summary>

![Overview in light mode](docs/screenshots/overview-light.png)

</details>

### 📊 Overview dashboard
Calls, conversion, confidence, communication, upsell acceptance and call length, each compared with the
previous period. **Opportunity conversion** is tracked separately from overall conversion, so pure
service calls (where selling wasn't appropriate) don't count against you. Charts cover conversion
trend, call outcomes, confidence and skill development, why offers were declined, and the areas you
most often flag for improvement. Filter by today, 7 days, 30 days, a month, all time or a custom range.

### ⚡ Log a call in seconds
A compact form built for the gap between calls: chips and yes/no toggles instead of typing.
Follow-up questions only appear when they're relevant (opportunity → offer → sale → why declined).
It captures:

- call length, type, and whether the customer's issue was resolved
- transactions, products sold (mobile, TV) and recontracts, with the **enrich %** worked out as you type
- upsell details, with the monthly and yearly price difference calculated automatically
- how confident you felt and how well you communicated (1–5)
- what to improve next time, plus optional notes with a privacy reminder

Shortcuts: `Alt+L` opens the logger, `Ctrl/⌘+Enter` saves.

![Log a call](docs/screenshots/log-call.png)

### 🧭 Coaching & reviews
Rule-based coaching that looks for patterns in your recent calls, for example *"Price objections are
your most recorded sales barrier"* or *"Offers where you explained the benefits closed more often"*.
Every insight is labelled **self-reported**, **trend** or **association, not proof of cause**, so a
correlation is never presented as a fact. You also get practice tips for your most-flagged skill areas
and an automatic monthly review: calls, sales, strongest skill, top objection, and a suggested focus.

![Coaching and monthly reviews](docs/screenshots/coaching.png)

### 🏁 Goals
Set your own targets (sales KPIs, confidence, objection handling, reflection habits). Progress is
measured automatically on the last 30 days, with milestone markers at 25 / 50 / 75 / 100%. Goals
can be edited, completed or archived.

![Goals](docs/screenshots/goals.png)

### 🗂 Call history
Search and filter every call, open one to edit it, or delete it. Export to **CSV** or **JSON**, and
import a JSON backup.

![Call history](docs/screenshots/history.png)

### ☁️ Cloud sync (optional)
Sign in to back up and sync across devices through your own Supabase project. Without it, everything
stays in your browser.

### 🌗 Design
Dark and light themes, a collapsible sidebar, animated statistics and a layout that works on desktop
and mobile.

---

## Privacy

This is a personal development tool, not a CRM. Data is stored in the browser, and in your own Supabase
project only if you sign in. **Never record customer names, phone or account numbers, addresses,
payment details or anything else that could identify a customer.** This repository contains no
customer or employer data.

---

## Getting started

```bash
flutter pub get
flutter run -d chrome
```

Tests and analysis:

```bash
flutter analyze && flutter test
```

### Cloud sync setup (Supabase)

1. Create a free project at [supabase.com](https://supabase.com).
2. In **SQL Editor**, run [`supabase/schema.sql`](supabase/schema.sql). It creates the `call_records` and
   `goals` tables with row-level security, so each account can only ever see its own rows.
3. Copy `supabase.example.json` to `supabase.json` and fill in your **Project URL** and **publishable key**
   (Project Settings → API keys). `supabase.json` is git-ignored. Never use the secret / service_role key.
4. Run with `flutter run -d chrome --dart-define-from-file=supabase.json`.
5. In the app, open **Settings → Cloud sync** and create an account or sign in.

To keep it to yourself, create your account first, then turn off **Authentication → Sign In / Providers →
Allow new users to sign up** in Supabase.

### Deploying to GitHub Pages

1. Add `SUPABASE_URL` and `SUPABASE_ANON_KEY` as repository secrets (optional; without them the site runs
   in browser-only mode).
2. Set **Settings → Pages → Source** to **GitHub Actions**.
3. Push to `main`. [`.github/workflows/deploy.yml`](.github/workflows/deploy.yml) analyses, tests, builds
   and deploys.
4. Add the Pages URL under Supabase **Authentication → URL Configuration**.

---

## Project structure

```
lib/
  data/      store (state + local storage), Supabase sync
  logic/     analytics, sales targets, coaching rules
  models/    call record and goal models
  theme/     colours, typography and component styling
  ui/        shell, pages, call logger, charts, widgets
supabase/    database schema
docs/        screenshots
test/        unit tests for analytics, KPIs and coaching
```

## Built with

Flutter Web (`material_ui`), [fl_chart](https://pub.dev/packages/fl_chart) (MIT),
[shared_preferences](https://pub.dev/packages/shared_preferences) (BSD-3),
[supabase_flutter](https://pub.dev/packages/supabase_flutter) (MIT),
[google_fonts](https://pub.dev/packages/google_fonts) (Apache-2.0) with Inter (SIL OFL) and
[intl](https://pub.dev/packages/intl) (BSD-3). The colour palette takes cues from shadcn/ui and
Tailwind (MIT); no code was copied.

## Licence

MIT. See [LICENSE](LICENSE).
