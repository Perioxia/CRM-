# Play Data Safety / App Store privacy answers

Single source of truth for the store privacy questionnaires. Keep this in sync
with the public policy at `/privacy` (`frontend/app/privacy/page.jsx`) and the
data-safety section of `../STORE_RELEASE.md`.

## Data collected

| Data type | Collected | Purpose | Linked to user | Shared |
|---|---|---|---|---|
| Name, email address, phone number of the signed-in user | Yes | Account sign-in and profile | Yes | No |
| CRM records (leads, clients, deals, quotes, invoices, and the customer names and contact details in them) | Yes | App functionality: the records the user's company gives them access to | Yes | No |
| Messages (team chat, WhatsApp threads with customers, AI assistant questions) | Yes | App functionality | Yes | No |
| Files and photos the user picks to attach (team chat, bug report) | Yes | App functionality | Yes | No |
| Auth tokens | Yes (device secure storage) | Keep the user signed in | Yes | No |
| Language and theme choice | Device only | App settings | No | No |

## Data NOT collected

- No advertising or ad ID.
- No third-party analytics SDK.
- No precise or approximate location.
- No device address book, and no files or photos the user did not pick.
- No device identifiers.

## Sharing / selling

- No data is sold.
- No data is shared for advertising or analytics.
- Sub-processors are used only for features a company enables: Razorpay
  (payments), Gupshup (WhatsApp), Exotel (calls), Google Gemini (AI assistant
  questions), Google / Microsoft (opt-in mailbox and calendar OAuth). These are backend integrations; the mobile app
  itself talks only to the Perioxia API over HTTPS.

## Security practices

- Data encrypted in transit (HTTPS).
- Auth tokens stored in OS secure storage (Keystore / Keychain).
- Optional TOTP two-factor authentication when the company enables it.
- Users can request data export / deletion from the web app's privacy settings (DPDP, 6.19).

## Before submitting

- The app can create a company account, and both stores require a way to delete an
  account from such an app. The app has none yet.
- The public policy at `/privacy` does not mention attachments or the AI assistant.

## Permissions

- `INTERNET` only. No camera, location, contacts, or storage permissions in v1.
