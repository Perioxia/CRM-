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
| Voice audio during calls made or taken in the app | Processed in real time, not recorded | App functionality: calling leads, clients and colleagues | Yes | Twilio for lead and client calls, only for companies that set up calling. Team chat audio goes between the two phones, or through a relay |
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
  (payments), Gupshup (WhatsApp), Exotel and Twilio (calls), Google Gemini (AI
  assistant questions), Google / Microsoft (opt-in mailbox and calendar OAuth).
- The mobile app talks to the Perioxia API over HTTPS, with three exceptions: a call to a lead or client connects to
  Twilio directly (encrypted signalling and audio), a team chat call connects to the STUN / TURN servers the API names
  (Cloudflare, Google), and Microsoft or company SSO sign-in opens the provider's own page.

## Security practices

- Data encrypted in transit (HTTPS).
- Auth tokens stored in OS secure storage (Keystore / Keychain).
- Optional TOTP two-factor authentication when the company enables it.
- Users delete their own account in the app (Profile, "Delete account"). Data export and erasure of lead and client
  records is in the privacy actions (DPDP, 6.19).

## Before submitting

- Account deletion is in the app. Play also asks for a web address where deletion can be requested; there is none yet.
- The public policy at `/privacy` does not mention attachments, the AI assistant, or calling (microphone, Twilio and team chat calls).

## Permissions

- `INTERNET`, `ACCESS_NETWORK_STATE`.
- Calls: `RECORD_AUDIO` (asked at the first call), `MODIFY_AUDIO_SETTINGS`, `BLUETOOTH_CONNECT` (headsets),
  `FOREGROUND_SERVICE` + `FOREGROUND_SERVICE_MICROPHONE` (a call goes on in the background; Play asks for a
  declaration and a demo video), `POST_NOTIFICATIONS` (the ongoing-call notice), `VIBRATE`.
- iOS: microphone usage string and the `audio` background mode. The camera usage string is there because the WebRTC
  library links the camera API; the app never opens the camera.
- No location, contacts, or storage permissions.
