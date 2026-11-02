# PROGRESS (live log, kept by whoever is building)

**Rule:** update this file at the start of every work session, before every long step (build, big test run), after every finished step, and at every commit. Commit it together with the work. Newest log entries go at the top of the Log. Keep entries short and factual (what, result, evidence such as test counts). Never write a claim you did not check; use VERIFIED / UNVERIFIED / ASSUMPTION / NOT RUN.

## Now
- **Builder:** Codex (took over from Claude after S7)
- **Current slice:** S1-S7 verification; S8 authorized, not started
- **Current step:** stopped at S5 verification discrepancy; awaiting owner direction
- **State of the repo:** initial branch and clean working tree verified; verification documentation in progress

## Slice board
| Slice | Scope | Status | Commit | Tests | Phone | Owner approval |
|---|---|---|---|---|---|---|
| Phase 3 | Skeleton + /health screen | done | `0c374de` | 7 | installed | yes |
| S1 | Schedule + store + persistence (+ Q5 fixes) | done | `3dafc68` | 31 | installed | yes |
| S2 | Add Medicine sheet | done | `cc81cb0` | 37 | - | yes |
| S3 | Shell, dock, i18n, language sheet | done | `bfc74a8` | 51 | installed | yes |
| S4 | Home dashboard | done | `adbd14d` | 59 | installed | yes |
| S5 | Notification Center | done | `f56ac7e` | 66 | installed | yes |
| S6 | Doctors + Vault | done | `14f3e83` | 81 | installed | yes |
| S7 | Profile, vitals, simulated pulse + wearable | done | `f96b687` | 117 | installed | yes |
| S8 | Family + member profile + OTP | not started | | | | |
| S9 | Emergency SOS | not started | | | | |
| S10 | Govt Schemes, Insurance, Savings, Diet | not started | | | | |
| S11 | Backend AI proxy + Voice assistant | not started | | | | |
| S12 | Prescription scanner | not started | | | | |
| S13 | Notifications (Android reminders) | not started | | | | |
| Hardening | Browsers, CORS, run guide, Docker | not started | | | | |

## Open questions for the owner
1. Keep or remove the green "verified" check next to each demo doctor (S6)?
2. Owner to add `GEMINI_API_KEY` (later `GROQ_API_KEY`) to `Backend/.env`; install Docker.
3. The owner's video `migration/screenshots/ios-video/01_whatsapp_2026-11-02_19-21-14.mp4` is not reviewed: what flow does it show?

## Blockers
- S5 checklist discrepancy: notification-card refill renews expiry only for expired or soon-expiring medicine, whereas handoff §11.3 states Quick Refill / Reorder renew expiry. See STATUS verification table.

## Log (newest first)
- 2026-11-02 (Codex): VERIFIED `flutter analyze` clean and `flutter test` 117 passed, 1 skipped. FAILED S5 checklist: conditional expiry renewal in `flutter_app/lib/store/app_store.dart:448`; stopped before S8 as requested. Remaining checklist and runtime checks NOT RUN / UNVERIFIED.
- 2026-11-02 (Codex): VERIFIED initial branch `flutter-port` and clean working tree. S1-S7 verification in progress; next run Flutter checks and checklist.
- 2026-11-02 (Claude): S7 approved by the owner; handoff, AGENTS.md, start prompt and reference index written; new reference image `20_scanner_import_all_partial.jpg` and a video registered. Next: Codex verifies S1-S7, then S8.
