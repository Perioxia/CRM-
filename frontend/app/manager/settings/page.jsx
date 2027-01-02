'use client';

import { useState, useEffect } from 'react';
import Link from 'next/link';
import api from '../../../services/api';
import NotificationPreferencesPanel from '../../../components/shared/NotificationPreferencesPanel';
import { useAuth } from '../../../contexts/AuthContext';
import { useT } from '../../../contexts/LocaleContext';

export default function ManagerSettingsPage() {
    const t = useT();
    const { user } = useAuth();
    const [team, setTeam] = useState(null);
    const [error, setError] = useState('');

    useEffect(() => {
        api.get('/manager/monitoring')
            .then((res) => setTeam({ name: res.data.team_name, members: res.data.team_members }))
            .catch(() => setError(t("Could not load your team.")));
    }, []);

    return (
        <div className="mx-auto max-w-5xl px-6 pb-12 space-y-6 bg-page min-h-screen">
            <div className="py-4 border-b border-border">
                <h1 className="page-title">{t('Settings')}</h1>
                <p className="page-subtitle">{t('Your team and preferences')}</p>
            </div>

            <Link href="/settings/telephony" className="block bg-surface border border-border rounded-md p-4 hover:bg-surface-elevated">
                <h3 className="text-[14px] font-semibold text-primary">{t('Softphone / Telephony')}</h3>
                <p className="text-[12px] text-muted">{t('Browser calling and ring-mobile settings')}</p>
            </Link>

            {error && <p className="text-[13px] text-error">{t(error)}</p>}

            {team && (
                <div className="bg-surface border border-border rounded-md overflow-hidden">
                    <div className="px-4 py-3 border-b border-border">
                        <h2 className="text-[14px] font-semibold text-primary">{team.name || t('No team assigned')}</h2>
                        <p className="text-[12px] text-muted">{t('Team lead')}: {user?.full_name}</p>
                    </div>
                    {team.members.length === 0 ? (
                        <p className="px-4 py-8 text-center text-[13px] text-muted">{t('No sales executives on this team')}</p>
                    ) : (
                        <table className="w-full text-left text-[13px]">
                            <thead>
                                <tr className="border-b border-border text-muted">
                                    <th className="px-4 py-2 font-medium">{t('Name')}</th>
                                    <th className="px-4 py-2 font-medium">{t('Role')}</th>
                                    <th className="px-4 py-2 font-medium">{t('Joined team')}</th>
                                </tr>
                            </thead>
                            <tbody className="divide-y divide-border">
                                {team.members.map((member) => (
                                    <tr key={member.id} className="text-primary">
                                        <td className="px-4 py-2">{member.name}</td>
                                        <td className="px-4 py-2">{t(member.role)}</td>
                                        <td className="px-4 py-2 text-muted">
                                            {member.joined_at ? new Date(member.joined_at).toLocaleDateString('en-IN') : '—'}
                                        </td>
                                    </tr>
                                ))}
                            </tbody>
                        </table>
                    )}
                </div>
            )}

            <div className="bg-surface border border-border rounded-md p-4">
                <h2 className="text-[14px] font-semibold text-primary mb-3">{t('Notification preferences')}</h2>
                <NotificationPreferencesPanel />
            </div>
        </div>
    );
}
