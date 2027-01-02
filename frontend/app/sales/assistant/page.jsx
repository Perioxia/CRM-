'use client';

import AICompanyAssistant from '../../../components/AICompanyAssistant';
import { useT } from '../../../contexts/LocaleContext';

export default function SalesAssistantPage() {
  const t = useT();
  return (
    <div className="min-h-screen bg-page px-6 py-8">
      <AICompanyAssistant title={t("Sales AI Assistant")} />
    </div>
  );
}
