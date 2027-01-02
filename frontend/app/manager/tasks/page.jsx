'use client';

import { useState, useEffect } from 'react';
import { CornerDownRight, Briefcase, UserCircle, Plus, Check, Clock, User, X } from 'lucide-react';
import { startOfDay, isPast, isSameDay, isFuture } from 'date-fns';
import { parseTaskDueDate } from '../../../lib/taskDue';
import api from '../../../services/api';
import { useT } from '../../../contexts/LocaleContext';

export default function ManagerTasksPage() {
  const tr = useT();
    const [activeTab, setActiveTab] = useState('all');
    const [tasks, setTasks] = useState([]);
    const [loading, setLoading] = useState(true);
    const [showCreate, setShowCreate] = useState(false);
    const [creating, setCreating] = useState(false);
    const [teamMembers, setTeamMembers] = useState([]);
    const [form, setForm] = useState({ title: '', assignee_id: '', due_date: '', priority: 'medium' });

    useEffect(() => {
        fetchTasks();
        fetchTeam();
    }, []);

    const fetchTasks = async () => {
        try {
            const res = await api.get('/tasks/list');
            const raw = res.data?.items ?? res.data;
            setTasks(Array.isArray(raw) ? raw : []);
        } catch (err) {
            console.error(err);
        } finally {
            setLoading(false);
        }
    };

    const fetchTeam = async () => {
        try {
            const res = await api.get('/manager/monitoring');
            setTeamMembers(res.data?.team_members || []);
        } catch (err) {
            console.error(err);
        }
    };

    const handleCreate = async (e) => {
        e.preventDefault();
        if (!form.title.trim() || !form.assignee_id || !form.due_date) return;
        setCreating(true);
        try {
            await api.post(`/manager/tasks?title=${encodeURIComponent(form.title)}&assignee_id=${form.assignee_id}&due_date=${form.due_date}&priority=${form.priority}`);
            setShowCreate(false);
            setForm({ title: '', assignee_id: '', due_date: '', priority: 'medium' });
            fetchTasks();
        } catch (err) {
            alert(err.response?.data?.detail || tr("Failed to create task"));
        } finally {
            setCreating(false);
        }
    };

    const toggleTask = async (id) => {
        const task = tasks.find(t => t.id === id);
        if (!task) return;

        const isCompleted = (task.status || '').toLowerCase() === 'completed';
        const nextStatus = isCompleted ? 'Pending' : 'Completed';

        try {
            await api.put(`/tasks/${id}`, { status: nextStatus });
            await fetchTasks(); // re-sync from backend so refresh shows correct state
        } catch (err) {
            alert(err.response?.data?.detail || tr("Failed to update task"));
            console.error(err);
        }
    };

    const getTasksForTab = () => {
        if (!tasks.length) return [];
        
        if (activeTab === 'all') return tasks.filter(t => (t.status || '').toLowerCase() !== 'completed');
        if (activeTab === 'Completed') return tasks.filter(t => (t.status || '').toLowerCase() === 'completed');
        
        const today = startOfDay(new Date());
        return tasks.filter(t => {
            const isCompleted = (t.status || '').toLowerCase() === 'completed';
            if (isCompleted) return false;
            
            const dueRaw = t.due_date_iso || t.due_date;
            if (!dueRaw) return false;
            const due = parseTaskDueDate(dueRaw);
            if (!due) return false;
            const dueDay = startOfDay(due);
            if (activeTab === 'Overdue') {
                return isPast(dueDay) && !isSameDay(dueDay, today);
            }
            if (activeTab === 'Today') return isSameDay(dueDay, today);
            if (activeTab === 'Upcoming') {
                return isFuture(dueDay) && !isSameDay(dueDay, today);
            }
            return false;
        });
    };

    return (
        <div className="min-h-screen bg-page">
            <div className="page-header">
                <div>
                    <h1 className="page-title">{tr("Team tasks")}</h1>
                    <p className="page-subtitle">{tr("Work assigned across the team")}</p>
                </div>
                <button onClick={() => setShowCreate(true)} className="btn btn-primary">
                    <Plus size={14} />{' '}{tr("Add task")}</button>
            </div>

            {showCreate && (
                <div className="fixed inset-0 bg-black/40 z-50 flex items-center justify-center p-4" onClick={() => setShowCreate(false)}>
                    <div className="bg-surface rounded-xl shadow-2xl border border-border w-full max-w-md" onClick={e => e.stopPropagation()}>
                        <div className="flex items-center justify-between px-5 py-4 border-b border-border">
                            <h3 className="text-base font-bold text-primary">{tr("Assign New Task")}</h3>
                            <button onClick={() => setShowCreate(false)} className="text-muted hover:text-primary"><X size={18} /></button>
                        </div>
                        <form onSubmit={handleCreate} className="p-5 space-y-3">
                            <input required placeholder={tr("Task Title *")} value={form.title} onChange={e => setForm({ ...form, title: e.target.value })}
                                className="w-full px-3 py-2 bg-surface border border-border rounded-lg text-sm text-primary placeholder:text-muted focus:ring-2 focus:ring-accent/20 focus:border-accent" />
                            <select required value={form.assignee_id} onChange={e => setForm({ ...form, assignee_id: e.target.value })}
                                className="w-full px-3 py-2 bg-surface border border-border rounded-lg text-sm text-primary focus:ring-2 focus:ring-accent/20 focus:border-accent">
                                <option value="">{tr("Assign to... *")}</option>
                                {teamMembers.map(m => <option key={m.id} value={m.id}>{m.name}</option>)}
                            </select>
                            <input required type="date" value={form.due_date} onChange={e => setForm({ ...form, due_date: e.target.value })}
                                className="w-full px-3 py-2 bg-surface border border-border rounded-lg text-sm text-primary focus:ring-2 focus:ring-accent/20 focus:border-accent" />
                            <select value={form.priority} onChange={e => setForm({ ...form, priority: e.target.value })}
                                className="w-full px-3 py-2 bg-surface border border-border rounded-lg text-sm text-primary focus:ring-2 focus:ring-accent/20 focus:border-accent">
                                <option value="low">{tr("Low Priority")}</option>
                                <option value="medium">{tr("Medium Priority")}</option>
                                <option value="high">{tr("High Priority")}</option>
                            </select>
                            <button type="submit" disabled={creating}
                                className="w-full py-2.5 bg-accent hover:bg-accent-hover text-white font-bold rounded-lg text-sm disabled:opacity-50 transition-all">
                                {creating ? tr("Creating...") : tr("Create & Assign Task")}
                            </button>
                        </form>
                    </div>
                </div>
            )}

            <div className="max-w-5xl mx-auto px-6 space-y-4">
                <div className="flex items-center gap-1 p-1 bg-surface-elevated/50 border border-border rounded-lg w-fit">
                    {['all', 'Overdue', 'Today', 'Upcoming', 'Completed'].map((tab) => (
                        <button key={tab} onClick={() => setActiveTab(tab)}
                            className={`px-3 py-1 text-[11px] font-bold uppercase tracking-wider rounded-md transition-all ${activeTab === tab
                                ? 'bg-surface text-accent shadow-sm ring-1 ring-border' : 'text-muted hover:text-secondary hover:bg-surface-elevated'}`}>
                            {tab === 'all' ? tr("All") : tab}
                        </button>
                    ))}
                </div>

                <div className="overflow-x-auto">
                    <div className="bg-surface border border-border rounded shadow-sm overflow-hidden min-w-[600px] min-h-[400px]">
                        <div className="divide-y divide-border/50">
                            {loading ? (
                                <div className="p-16 text-center text-muted text-[13px] font-medium animate-pulse">{tr("Loading tasks...")}</div>
                            ) : getTasksForTab().length === 0 ? (
                                <div className="p-16 text-center text-muted text-[13px] font-medium italic">{tr("No tasks found.")}</div>
                            ) : (
                                getTasksForTab().map((task) => {
                                    const isCompleted = (task.status || '').toLowerCase() === 'completed';
                                    return (
                                    <div key={task.id}
                                        className={`group flex items-center gap-4 px-5 py-3 hover:bg-surface-elevated/20 transition-colors ${isCompleted ? 'opacity-40 saturate-0' : ''}`}>
                                        <button onClick={() => toggleTask(task.id)}
                                            className={`shrink-0 w-4 h-4 rounded border transition-all flex items-center justify-center ${isCompleted
                                                ? 'bg-success border-success text-white' : 'border-border-strong hover:border-accent text-transparent bg-surface'}`}>
                                            <Check size={10} strokeWidth={4} />
                                        </button>
                                        <div className="flex-1 min-w-0">
                                            <div className="flex items-center gap-3">
                                                <span className={`text-[13px] font-bold text-primary group-hover:text-accent transition-colors ${isCompleted ? 'line-through opacity-50' : ''}`}>
                                                    {task.title}
                                                </span>
                                                {task.assigned_to && (
                                                    <span className="text-[10px] font-bold uppercase tracking-wider text-muted bg-surface-elevated px-1.5 py-0.5 rounded border border-border">
                                                        <User size={9} className="inline mr-1" />{task.assigned_to}
                                                    </span>
                                                )}
                                                {task.priority && (() => {
                                                    const priority = String(task.priority).toLowerCase();
                                                    return (
                                                        <span className={`text-[10px] font-bold uppercase tracking-wider px-1.5 py-0.5 rounded border ${priority === 'high' ? 'text-red-600 bg-red-50 border-red-200' :
                                                            priority === 'medium' ? 'text-amber-600 bg-amber-50 border-amber-200' :
                                                                'text-slate-500 bg-slate-50 border-slate-200'}`}>
                                                            {priority}
                                                        </span>
                                                    );
                                                })()}
                                            </div>
                                        </div>
                                        <div className="shrink-0 flex items-center gap-2 tabular-nums">
                                            <div className="flex items-center gap-1.5 text-[11px] font-bold uppercase tracking-tight text-muted">
                                                <Clock size={12} strokeWidth={2.5} />
                                                {task.dueDate || task.due_date || tr("No date")}
                                            </div>
                                        </div>
                                    </div>
                                    )
                                })
                            )}
                        </div>
                    </div>
                </div>

                <div className="bg-surface-elevated/30 border border-border p-3 rounded flex items-center justify-between text-[11px] font-bold text-muted uppercase tracking-tight">
                    <div className="flex items-center gap-4">
                        <span>{getTasksForTab().length}{' '}{tr("tasks")}</span>
                        <div className="w-1 h-1 bg-border rounded-full" />
                        <span>{tr("Completion:")}{' '}{Math.round(((tasks.filter(t => (t.status || '').toLowerCase() === 'completed').length) / (tasks.length || 1)) * 100)}%
                        </span>
                    </div>
                    <div className="flex items-center gap-2">
                        <div className="w-1.5 h-1.5 bg-success rounded-full shadow-[0_0_8px_rgba(34,197,94,0.4)]" />
                        <span>{tr("Live")}</span>
                    </div>
                </div>
            </div>
        </div>
    );
}
