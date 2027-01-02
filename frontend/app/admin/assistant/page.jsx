'use client';

import AICompanyAssistant from '../../../components/AICompanyAssistant';
import { useT } from '../../../contexts/LocaleContext';

export default function AdminAssistantPage() {
  const t = useT();
  return (
    <div className="min-h-[calc(100vh-72px)]">
      <AICompanyAssistant title={t("Admin AI Assistant")} />
    </div>
  );
}

