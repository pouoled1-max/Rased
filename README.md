# راصد · Rased

Personal finance tracker for iPhone that reads Saudi bank SMS (through a Shortcuts automation) and turns them into a daily budget.

- **Automatic capture:** a Messages automation passes bank SMS to the "أضف رسالة بنك" action. The parser handles Arabic and English layouts (Al Rajhi, SNB, Alinma, STC Bank, Barq and generic labelled messages), skips OTPs, declined and promo messages, detects wallet top-ups and transfers between your own accounts.
- **Daily budget:** budget cycle runs payday → payday; today's allowance = what's left ÷ days left. Morning notification, per-transaction alerts, evening and weekly recaps, bill reminders.
- **Plan:** commitments (bills, subscriptions, Tabby/Tamara installments) auto-matched to payments, category budgets, savings goals, IOUs, "can I afford it?".
- **Insights:** categories, 6-cycle trend, weekday and time-of-day patterns, top merchants, records, calendar heatmap.
- **Widgets:** Home and Lock Screen.
- All data stays on the device; JSON backup and CSV export.

## Build
Every push to `main` runs GitHub Actions on a Mac:
1. `tools/ParserTests` checks the SMS parser against synthetic messages.
2. XcodeGen creates the project from `project.yml`; an unsigned IPA is built, the binaries get their app-group entitlement with `ldid`, and the IPA is published as a release for SideStore.
3. Simulator screenshots of every screen are published under the `screenshots` release for design review.

Install: https://github.com/pouoled1-max/Rased/releases/latest/download/Rased.ipa
