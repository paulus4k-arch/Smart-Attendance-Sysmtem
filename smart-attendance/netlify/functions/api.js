const crypto = require('crypto');
const E = process.env;
async function db(path, method = 'GET', body, prefer = 'return=representation') {
  const base = E.SUPABASE_URL.replace(/\/(rest\/v1\/?)?$/, '');
  const r = await fetch(`${base}/rest/v1/${path}`, { method, body: body && JSON.stringify(body),
    headers: { apikey: E.SUPABASE_SECRET_KEY, 'Content-Type': 'application/json', Prefer: prefer } });
  const t = await r.text();
  if (!r.ok) throw Object.assign(new Error(t), { pg: t });
  return t ? JSON.parse(t) : [];
}
const out = (s, b) => ({ statusCode: s, headers: { 'Content-Type': 'application/json', 'Cache-Control': 'no-store' }, body: JSON.stringify(b) });
const bad = m => out(400, { error: m });
const q = encodeURIComponent;
const metres = (a, b, c, d) => {
  const r = x => x * Math.PI / 180;
  const h = Math.sin(r(c - a) / 2) ** 2 + Math.cos(r(a)) * Math.cos(r(c)) * Math.sin(r(d - b) / 2) ** 2;
  return Math.round(12742000 * Math.asin(Math.sqrt(h)));
};
exports.handler = async ev => {
  try {
    const p = JSON.parse(ev.body || '{}');
    if (p.action === 'lookup' || p.action === 'mark') {
      const [s] = await db(`sessions?code=eq.${q(p.code)}&open=is.true`);
      if (!s) return bad('This class is closed or the code is wrong.');
      const [st] = await db(`students?index_no=eq.${q(p.index)}`);
      if (!st) return bad('Index number not found. See your lecturer.');
      if (p.action === 'lookup') return out(200, st);
      if (!/^data:image\/jpeg;base64,[A-Za-z0-9+/=]{1000,200000}$/.test(p.photo)) return bad('Take your selfie again.');
      let distance = null;
      if (s.lat != null) {
        if (typeof p.lat !== 'number' || typeof p.lng !== 'number') return bad('Turn on location, then reload.');
        distance = metres(s.lat, s.lng, p.lat, p.lng);
        if (distance - Math.min(p.accuracy || 0, 100) > 150) return bad(`You are about ${distance} m from the class.`);
      }
      try {
        const [row] = await db('attendance', 'POST', { code: s.code, index_no: st.index_no, photo: p.photo, distance });
        return out(200, { ...st, at: row.at, title: s.title });
      } catch (e) {
        if (String(e.pg).includes('23505')) return bad('You have already signed for this class.');
        throw e;
      }
    }
    const hash = x => crypto.createHash('sha256').update(String(x)).digest();
    const same = (a, b) => !!b && crypto.timingSafeEqual(hash(a), hash(b));
    if (!(same(p.email, E.ADMIN_EMAIL) && same(p.password, E.ADMIN_PASSWORD)))
      return out(401, { error: 'Wrong email or password.' });
    if (p.action === 'sessions') return out(200, await db('sessions?order=created_at.desc&limit=50'));
    if (p.action === 'create') return out(200, await db('sessions', 'POST', {
      code: crypto.randomBytes(5).toString('hex'), title: String(p.title || 'Class'), lat: p.lat, lng: p.lng }));
    if (p.action === 'close') return out(200, await db(`sessions?code=eq.${q(p.code)}`, 'PATCH', { open: false }));
    if (p.action === 'records') return out(200, {
      rows: await db(`attendance?code=eq.${q(p.code)}&select=index_no,at,distance,photo,students(name)&order=at`),
      students: await db('students?select=index_no,name&order=index_no') });
    if (p.action === 'add') return out(200, await db('students', 'POST', p.students, 'resolution=merge-duplicates,return=representation'));
    return bad('Unknown request.');
  } catch (e) {
    console.error(e);
    return out(500, { error: 'Server problem. Check the Netlify settings and the SQL step.' });
  }
};
