const http = require('http'), fs = require('fs'), crypto = require('crypto');
const { TOKEN_SECRET, DRIVER_KEY, PORT = 3000 } = process.env;
if (!TOKEN_SECRET || !DRIVER_KEY) throw new Error('Set TOKEN_SECRET and DRIVER_KEY in .env');

const FILE = __dirname + '/data.json';
const db = fs.existsSync(FILE) ? JSON.parse(fs.readFileSync(FILE)) : { users: {}, bookings: [] };
const save = () => fs.writeFileSync(FILE, JSON.stringify(db));
const positions = new Map();
const hash = (p, salt) => crypto.scryptSync(p, salt, 32).toString('hex');
const sign = (s) => crypto.createHmac('sha256', TOKEN_SECRET).update(s).digest('hex');
const same = (a, b) => a.length === b.length && crypto.timingSafeEqual(Buffer.from(a), Buffer.from(b));
const token = (user) => { const s = `${user}.${Date.now() + 7 * 864e5}`; return `${s}.${sign(s)}`; };
function who(req) {
  const [user, exp, mac = ''] = (req.headers.authorization || '').slice(7).split('.');
  return exp > Date.now() && same(Buffer.from(mac).toString(), sign(`${user}.${exp}`)) ? user : null;
}

function route(req, url, body) {
  const path = url.pathname, m = req.method;
  if (m === 'POST' && (path === '/api/register' || path === '/api/login')) {
    const { user, password } = body;
    if (!/^\w{3,20}$/.test(user) || typeof password !== 'string' || password.length < 8)
      return [400, 'Username 3-20 letters or digits, password 8+ characters'];
    const known = Object.hasOwn(db.users, user) ? db.users[user] : null;
    if (path === '/api/register') {
      if (known) return [409, 'Username taken'];
      const salt = crypto.randomBytes(16).toString('hex');
      db.users[user] = { salt, hash: hash(password, salt) };
      save();
    } else if (!known || !same(known.hash, hash(password, known.salt))) return [401, 'Wrong username or password'];
    return [200, { token: token(user) }];
  }
  if (m === 'GET' && path === '/api/seats') {
    const busId = url.searchParams.get('busId'), date = url.searchParams.get('date');
    return [200, db.bookings.filter((b) => b.busId === busId && b.date === date).flatMap((b) => b.seats)];
  }
  const loc = path.match(/^\/api\/buses\/([^/]+)\/location$/);
  if (loc) {
    const id = decodeURIComponent(loc[1]);
    if (m === 'GET') return positions.has(id) ? [200, { progress: positions.get(id) }] : [404, 'No position yet'];
    if (req.headers['x-driver-key'] !== DRIVER_KEY) return [401, 'Bad driver key'];
    if (!(body.progress >= 0 && body.progress <= 1)) return [400, 'progress must be 0 to 1'];
    positions.set(id, body.progress);
    return [200, { ok: true }];
  }
  const user = who(req);
  if (!user) return [401, 'Please log in'];
  if (m === 'GET' && path === '/api/bookings') return [200, db.bookings.filter((b) => b.user === user)];
  if (m === 'POST' && path === '/api/bookings') {
    const { busId, name, from, to, date, seats, total } = body;
    const ok = [busId, name, from, to].every((v) => typeof v === 'string') && /^\d{4}-\d\d-\d\d$/.test(date) &&
      Array.isArray(seats) && seats.length && new Set(seats).size === seats.length &&
      seats.every((s) => Number.isInteger(s) && s >= 1 && s <= 32) && Number.isInteger(total);
    if (!ok) return [400, 'Invalid booking'];
    if (db.bookings.some((b) => b.busId === busId && b.date === date && b.seats.some((s) => seats.includes(s))))
      return [409, 'Seat already booked'];
    db.bookings.push({ id: crypto.randomUUID(), user, busId, name, from, to, date, seats, total });
    save();
    return [201, { ok: true }];
  }
  const del = path.match(/^\/api\/bookings\/([\w-]+)$/);
  if (m === 'DELETE' && del) {
    const i = db.bookings.findIndex((b) => b.id === del[1] && b.user === user);
    if (i < 0) return [404, 'Booking not found'];
    db.bookings.splice(i, 1);
    save();
    return [200, { ok: true }];
  }
  return [404, 'Not found'];
}

http.createServer((req, res) => {
  let raw = '';
  req.on('data', (c) => { raw += c; if (raw.length > 1e4) req.destroy(); });
  req.on('end', () => {
    let out;
    try {
      out = route(req, new URL(req.url, 'http://x'), JSON.parse(raw || '{}'));
    } catch {
      out = [400, 'Bad request'];
    }
    const [code, data] = out;
    res.writeHead(code, { 'content-type': 'application/json' });
    res.end(JSON.stringify(typeof data === 'string' ? { error: data } : data));
  });
}).listen(PORT, () => console.log(`Bus server on port ${PORT}`));
