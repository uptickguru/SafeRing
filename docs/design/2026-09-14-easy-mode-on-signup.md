# Easy mode on signup (ADOPTED 2026-09-14)

## Decision
**Easy vs Standard is chosen during onboarding** — free, not paywalled. Change anytime in Settings → Display.

## Onboarding order (locked)

| # | Step | Notes |
|---|------|--------|
| 0 | Welcome | Tagline · Continue |
| 1 | **Who is this phone for?** | **Personal** / **Trusted contact** (never Senior/Caretaker) |
| 2 | **How should this phone look?** | **Easy** / **Standard** · **NEW** |
| 3 | Your name | |
| 4 | Who we reach (name + phone) | Free = one trusted |
| 5 | Family password → Begin | |

## Defaults (suggestions only — user still taps)

| Role picked | Suggested density |
|-------------|-------------------|
| Personal | **Easy** pre-selected |
| Trusted contact | **Standard** pre-selected |

User can override before Continue. Stored preference wins after signup.

## What each means

| | Easy | Standard |
|--|------|----------|
| Home | Giant HELP owns glass; fewer chrome tools | Protection status + Protect + tools; HELP present not only hero |
| Audience | Simple daily use | Higher tool density / store-modern look |
| Price | Free | Free |
| Care upgrade | Separate (check-in / peace strip) | Same |

## Storage

| Key (suggested) | Values |
|-----------------|--------|
| `displayDensity` | `easy` \| `standard` |
| Set at | Onboarding step 2 + Settings |
| iOS | `AppModeStore` or small `DisplayDensityStore` + AppStorage |
| Android | encrypted prefs alongside `AppModeStore` |

## Not this

- Easy is **not** the same as Senior Care paid upgrade (check-in / peace)
- Do not label Easy as “Senior mode” in UI
- Do not skip the step and only bury density in Settings

## Mockup

- HTML: `docs/design/2026-09-14-gmg-shield-two-phase-ui-concept.html` → toggle **Signup**
- Shots: `docs/design/two-phase-shots/ios-onboard-*.png`

## Impl note (when building)

Add one `OnboardingDensityStep` between role and name; wire home shells already planned for Standard vs Easy; Settings row **Display** edits same key.
