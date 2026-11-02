# Slice S5: Notification Center

Date: 2026-11-02. S3 and S4 were approved by you before this slice.

## Swift sources ported (read in full)
| Swift | Dart |
|---|---|
| `Views/NotificationCenterView.swift:3-299` (screen, filters, card rows) | `lib/features/notifications/notification_center_sheet.dart` |
| `RefillInventorySheetView` (`:302-373`) | `lib/features/notifications/refill_inventory_sheet.dart` |
| `NotificationType.iconName/iconColorHex` (`Models.swift:173-191`) | `lib/features/notifications/notification_style.dart` |
| Actions in `DataStore` | `AppStore.markNotificationRead / dismissNotification / clearAllNotifications / markNotificationsSeen / refillAndRenewBatch` |

## Behaviours and status
| Behaviour (Swift ref) | Status |
|---|---|
| Opens from the Home bell; "Done" resets the badge to 0 (notifications stay unread) (`:181-183`) | ✅ |
| "Clear All" (only when there are alerts) empties the list and resets the badge (`:168-178`) | ✅ |
| Filters All Alerts / Low Stock / Expiring Soon / Doctor, empty state "No Alerts in this Category" (`:13-31`, `:126-139`) | ✅ |
| Card: type icon + colour, title, time-ago (30m / 2h / 4h / 6h), message (`:216-253`) | ✅ |
| Low stock: "1-Tap Quick Refill (+30 Pills)"; expiry: "Reorder Fresh Batch". Both refill +30 (renewing an expiring batch), mark the alert read, show "Stock Updated" (`:144-151`, `:257-285`) | ✅ |
| Dismiss removes one alert (badge not recomputed, as Swift) (`:152-155`) | ✅ |
| "Refill Medicine Stock" → inventory sheet: stock, expiry, batch, "+30 Refill" which **always** sets expiry to now + 6 months (`:342-348`) | ✅ exact port |
| "Fire Real Notification (2s)" → real OS notification with Take / Skip | ⏸ S13 (shows which slice) |
| `AddManualNotificationModalView` (`:376-456`) | not reachable: `showingAddTestAlertSheet` is never set to true in Swift (VERIFIED by reading `:9, :188`). Not ported, same as the iOS UI |

## Tests (VERIFIED)
```
flutter analyze -> No issues found!
flutter test    -> +66 ~1: All tests passed!
```
`test/features/notification_center_test.dart` (7): seeded cards, filters + empty state, Quick Refill, Reorder, Dismiss / Clear All / badge, Done, Refill Stock sheet (+30 and expiry renewal).

Found and fixed while checking renders: a row where `Flexible` + `Expanded` split the width 50/50 and cut the button label ("1-Tap Quick Refi…"); a test that tapped an off-screen filter pill.

## Renders and phone
- `screenshots/flutter/s5_notification_center.png`, `s5_refill_stock.png` (390×844 @2x) vs `screenshots/ios/09_notification_center.jpg`: same bar, pills, cards, colours, buttons and order.
- Differences: Nunito is wider than SF Rounded, so the "Fire Real Notification (2s)" label scales down slightly; Material icons replace SF Symbols.
- **Phone:** debug APK installed (`Success`). Not launched; no input sent.

## Parity checklist for you
- [ ] Home bell opens the sheet; badge disappears after Done
- [ ] Filters and empty state
- [ ] Quick Refill / Reorder show "Stock Updated" and add 30 pills
- [ ] Dismiss and Clear All
- [ ] Refill Medicine Stock sheet looks right and the buttons work
