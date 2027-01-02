'use client';

import { useT } from '../contexts/LocaleContext';

// The same wording is on the app's privacy screen (public_info_screens.dart).
export default function PrivacyDataSections() {
  const t = useT();
  return (
    <>
      <section className="mt-8 space-y-3">
        <h2 className="text-xl font-semibold text-gray-900">{t("Team chat, files and calls")}</h2>
        <p>
          {t("Team chat messages, and any photos, videos, audio or documents you attach, are stored on our servers and shown to the people in that conversation. Message text and file names are encrypted in our database; attached files are stored as uploaded. Chat is not end-to-end encrypted: our server can read it.")}
        </p>
        <p>
          {t("Chat messages and files are not deleted automatically, and what you sent stays with your company's records after your own account is deleted. They are not sent to an AI provider.")}
        </p>
        <p>
          {t("Voice calls connect the two devices directly where possible. To set one up, your app or browser contacts connection servers run by Cloudflare and Google, which see your IP address; the other person's device can see it too. We record who called whom and when, but no audio.")}
        </p>
      </section>

      <section className="mt-8 space-y-3">
        <h2 className="text-xl font-semibold text-gray-900">{t("AI assistant")}</h2>
        <p>
          {t("When you send a message to the AI assistant, our server passes it to an AI provider, OpenAI or Google (Gemini), to work out the reply. Sent with it are up to the last 12 messages of that assistant conversation (which can include information from your company's records), your role, your user and team ID numbers, and the name of the screen.")}
        </p>
        <p>
          {t("Anything you type is included, such as customer names or phone numbers. We keep your assistant requests and replies, and delete them if your account is deleted.")}
        </p>
      </section>
    </>
  );
}
