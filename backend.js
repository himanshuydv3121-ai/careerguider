// Use only the PUBLISHABLE key here. Never the secret or service_role key.
import { createClient } from 'https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2.45.4/+esm';
const db = createClient('https://YOUR-PROJECT.supabase.co', 'YOUR_PUBLISHABLE_KEY');
const run = async q => { const { data, error } = await q; if (error) throw error; return data; };

export const signUp = (email, password, role, full_name, adult) =>
  run(db.auth.signUp({ email, password, options: { data: { role, full_name, adult: String(adult) } } }));
export const signIn = (email, password) => run(db.auth.signInWithPassword({ email, password }));
export const signOut = () => run(db.auth.signOut());
export const myProfile = () => run(db.from('profiles').select().single());
export const addStudent = (display_name, class_level) =>
  run(db.from('students').insert({ display_name, class_level, consent_version: 'v1' }).select().single());
export const listStudents = () => run(db.from('students').select('*, results(*), notes(*)'));
export const saveResult = (student_id, scores, matches) =>
  run(db.from('results').insert({ student_id, scores, matches }));
export const share = (p_student, p_code) => run(db.rpc('share_with_counsellor', { p_student, p_code }));
export const unshare = (student_id, counsellor_id) =>
  run(db.from('shares').delete().match({ student_id, counsellor_id }));
export const addNote = (student_id, body) => run(db.from('notes').insert({ student_id, body }));
export const deleteStudent = id => run(db.from('students').delete().eq('id', id));
