'use client';

import { useEffect, useState } from 'react';
import api, { getActiveTeamId, setActiveTeamId } from '../services/api';
import { useT } from '../contexts/LocaleContext';

export default function TeamSwitcher({ className = '' }) {
  const tr = useT();
  const [teams, setTeams] = useState([]);
  const [loading, setLoading] = useState(true);
  const [value, setValue] = useState(getActiveTeamId() || '');

  useEffect(() => {
    let mounted = true;
    const run = async () => {
      try {
        setLoading(true);
        const res = await api.get('/teams/mine');
        if (!mounted) return;
        setTeams(res.data?.teams || []);
        const serverActive = res.data?.active_team_id;
        const current = getActiveTeamId();
        if (!current && serverActive) {
          setActiveTeamId(serverActive);
          setValue(String(serverActive));
        }
      } catch {
        // ignore (e.g. not logged in)
      } finally {
        if (mounted) setLoading(false);
      }
    };
    run();
    return () => {
      mounted = false;
    };
  }, []);

  if (loading) return null;
  if (teams.length === 0) {
    return (
      <span className={`text-[11px] text-muted font-medium ${className}`} title={tr("Ask an admin to add you to a team")}>{tr("No team")}</span>
    );
  }

  return (
    <div className={className}>
      <select
        value={value}
        onChange={(e) => {
          const v = e.target.value;
          setValue(v);
          setActiveTeamId(v);
          // Trigger global refresh to update all scoped components (dashboard, tasks, leads)
          window.location.reload();
        }}

        className="h-9 px-3 rounded-md border border-border bg-surface text-sm text-primary font-semibold"
      >
        <option value="" disabled>{tr("Select team")}</option>
        {teams.map((t) => (
          <option key={t.id} value={String(t.id)}>
            {t.name}
          </option>
        ))}
      </select>
    </div>
  );
}

