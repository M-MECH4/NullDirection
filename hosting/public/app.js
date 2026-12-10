import { initializeApp } from 'https://www.gstatic.com/firebasejs/11.6.0/firebase-app.js';
import {
  createUserWithEmailAndPassword,
  getAuth,
  onAuthStateChanged,
  signInWithEmailAndPassword,
  signOut,
  updateProfile,
} from 'https://www.gstatic.com/firebasejs/11.6.0/firebase-auth.js';
import {
  addDoc,
  collection,
  deleteDoc,
  doc,
  getDoc,
  getFirestore,
  onSnapshot,
  orderBy,
  query,
  serverTimestamp,
  setDoc,
  where,
} from 'https://www.gstatic.com/firebasejs/11.6.0/firebase-firestore.js';

async function loadFirebaseConfig() {
  const res = await fetch('/__/firebase/init.json');
  if (!res.ok) {
    throw new Error('Could not load Firebase Hosting config (/__/firebase/init.json).');
  }
  return res.json();
}

const firebaseConfig = await loadFirebaseConfig();

const app = initializeApp(firebaseConfig);
const auth = getAuth(app);
const db = getFirestore(app, 'nulldirection-db');

const state = {
  user: null,
  isAdmin: false,
  isRegisterMode: false,
  hazards: [],
  positions: [],
  news: [],
  unsubscribes: [],
};

const map = L.map('map').setView([3.0715, 101.5002], 13);
L.tileLayer('https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png', {
  maxZoom: 19,
  attribution: '&copy; OpenStreetMap contributors',
}).addTo(map);

const hazardLayer = L.layerGroup().addTo(map);
const userLayer = L.layerGroup().addTo(map);
let pickerMarker = null;

function escapeHtml(value) {
  return String(value ?? '')
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;')
    .replaceAll("'", '&#39;');
}

function toDate(val) {
  if (!val) return null;
  if (typeof val.toDate === 'function') return val.toDate();
  const d = new Date(val);
  return Number.isNaN(d.getTime()) ? null : d;
}

function formatDateTime(val) {
  const d = toDate(val);
  if (!d) return 'Just now';
  return d.toLocaleString(undefined, {
    year: 'numeric',
    month: 'short',
    day: '2-digit',
    hour: '2-digit',
    minute: '2-digit',
    second: '2-digit',
  });
}

function setPickerLocation(lat, lng, labelText) {
  document.getElementById('hazard-lat').value = Number(lat).toFixed(6);
  document.getElementById('hazard-lng').value = Number(lng).toFixed(6);

  if (pickerMarker) {
    pickerMarker.setLatLng([lat, lng]);
  } else {
    pickerMarker = L.marker([lat, lng]).addTo(map);
  }
  const popupLabel = labelText
    ? `${escapeHtml(labelText)}<br>${Number(lat).toFixed(6)}, ${Number(lng).toFixed(6)}`
    : `Selected GPS:<br>${Number(lat).toFixed(6)}, ${Number(lng).toFixed(6)}`;
  pickerMarker.bindPopup(popupLabel).openPopup();
  map.setView([lat, lng], Math.max(map.getZoom(), 14));
}

async function reverseGeocodeNominatim(lat, lng) {
  try {
    const res = await fetch(
      `https://nominatim.openstreetmap.org/reverse?format=jsonv2&lat=${encodeURIComponent(lat)}&lon=${encodeURIComponent(lng)}`
    );
    if (!res.ok) return null;
    const data = await res.json();
    return data.display_name || null;
  } catch {
    return null;
  }
}

async function searchLocationsNominatim(queryText) {
  const res = await fetch(
    `https://nominatim.openstreetmap.org/search?format=jsonv2&limit=5&q=${encodeURIComponent(queryText)}`
  );
  if (!res.ok) return [];
  const results = await res.json();
  if (!Array.isArray(results)) return [];
  return results.map((r) => ({
    latitude: Number(r.lat),
    longitude: Number(r.lon),
    locationName: r.display_name || queryText,
    source: 'OpenStreetMap',
  }));
}

async function forwardGeocodeNominatim(queryText) {
  const matches = await searchLocationsNominatim(queryText);
  return matches.length > 0 ? matches[0] : null;
}

function getInsertedLocations() {
  const seen = new Map();
  for (const h of state.hazards) {
    const key = h.locationName.trim().toLowerCase();
    if (key && !seen.has(key)) {
      seen.set(key, {
        locationName: h.locationName,
        latitude: h.latitude,
        longitude: h.longitude,
        source: 'Hazard',
      });
    }
  }
  for (const p of state.positions) {
    const key = p.locationName.trim().toLowerCase();
    if (key && !seen.has(key)) {
      seen.set(key, {
        locationName: p.locationName,
        latitude: p.latitude,
        longitude: p.longitude,
        source: 'User GPS',
      });
    }
  }
  return Array.from(seen.values());
}

function renderInsertedLocationOptions() {
  const select = document.getElementById('quick-fill-select');
  const datalist = document.getElementById('inserted-locations-list');
  const items = getInsertedLocations();

  const currentSelection = select.value;
  select.innerHTML =
    '<option value="">Quick-fill from inserted locations...</option>' +
    items
      .map(
        (item, idx) =>
          `<option value="${idx}">${escapeHtml(item.locationName)} (${item.source})</option>`
      )
      .join('');
  if (currentSelection !== '' && items[Number(currentSelection)]) {
    select.value = currentSelection;
  }

  datalist.innerHTML = items
    .map((item) => `<option value="${escapeHtml(item.locationName)}"></option>`)
    .join('');
}

function renderMap() {
  hazardLayer.clearLayers();
  userLayer.clearLayers();

  for (const h of state.hazards) {
    const isAdmin = h.sourceRole === 'admin';
    const marker = L.circleMarker([h.latitude, h.longitude], {
      radius: 9,
      color: '#0f172a',
      weight: 2,
      fillColor: isAdmin ? '#ef4444' : '#f59e0b',
      fillOpacity: 0.92,
    });

    const canDelete =
      state.isAdmin || (state.user && h.reportedByUid === state.user.uid);
    marker.bindPopup(`
      <strong>${escapeHtml(h.hazardType)}</strong><br/>
      <span>${escapeHtml(h.locationName)}</span><br/>
      <small>${escapeHtml(h.description)}</small><br/>
      <hr style="margin:6px 0;border-color:#cbd5e1;" />
      <small><b>Reported by:</b> ${escapeHtml(h.reportedBy)}</small><br/>
      <small><b>Time/Date:</b> ${escapeHtml(formatDateTime(h.reportedAt))}</small>
      ${
        canDelete
          ? `<div style="margin-top:8px;"><button type="button" data-delete-hazard="${escapeHtml(h.id)}" style="background:#ef4444;color:#fff;border:none;border-radius:6px;padding:4px 10px;cursor:pointer;font-size:12px;">Remove Marker</button></div>`
          : ''
      }
    `);
    marker.addTo(hazardLayer);
  }

  for (const p of state.positions) {
    const marker = L.circleMarker([p.latitude, p.longitude], {
      radius: 7,
      color: '#042f2e',
      weight: 2,
      fillColor: '#14b8a6',
      fillOpacity: 0.9,
    });
    marker.bindPopup(`
      <strong>${escapeHtml(p.userRealName)}</strong><br/>
      <span>${escapeHtml(p.locationName)}</span><br/>
      <small><b>GPS:</b> ${Number(p.latitude).toFixed(5)}, ${Number(p.longitude).toFixed(5)}</small><br/>
      <small><b>Time:</b> ${escapeHtml(formatDateTime(p.reportedAt))}</small><br/>
      <small><b>User-Agent:</b> ${escapeHtml(p.userAgent)}</small>
    `);
    marker.addTo(userLayer);
  }
}

function renderPositionsTable() {
  const q = document.getElementById('position-search').value.trim().toLowerCase();
  const tbody = document.getElementById('positions-tbody');

  const filtered = state.positions.filter((p) => {
    if (!q) return true;
    return (
      p.userRealName.toLowerCase().includes(q) ||
      p.locationName.toLowerCase().includes(q) ||
      p.userAgent.toLowerCase().includes(q)
    );
  });

  if (filtered.length === 0) {
    tbody.innerHTML =
      '<tr><td colspan="5">No matching user position reports found.</td></tr>';
    return;
  }

  tbody.innerHTML = filtered
    .map(
      (p) => `
      <tr>
        <td><strong>${escapeHtml(p.userRealName)}</strong></td>
        <td>${escapeHtml(formatDateTime(p.reportedAt))}</td>
        <td class="mono">${escapeHtml(p.userAgent)}</td>
        <td>${escapeHtml(p.locationName)}</td>
        <td class="mono">${Number(p.latitude).toFixed(6)}, ${Number(p.longitude).toFixed(6)}</td>
      </tr>
    `
    )
    .join('');
}

function renderHazardsTable() {
  const tbody = document.getElementById('hazards-tbody');
  if (state.hazards.length === 0) {
    tbody.innerHTML = '<tr><td colspan="6">No hazard markers recorded yet.</td></tr>';
    return;
  }

  tbody.innerHTML = state.hazards
    .map(
      (h) => `
      <tr>
        <td>
          <strong>${escapeHtml(h.hazardType)}</strong><br/>
          <span class="badge ${h.sourceRole === 'admin' ? 'badge-admin' : 'badge-crowd'}">
            ${h.sourceRole === 'admin' ? 'Admin' : 'Crowdsource'}
          </span>
        </td>
        <td>
          <strong>${escapeHtml(h.locationName)}</strong><br/>
          <small style="color:#94a3b8">${escapeHtml(h.description)}</small>
        </td>
        <td class="mono">${Number(h.latitude).toFixed(5)}, ${Number(h.longitude).toFixed(5)}</td>
        <td>${escapeHtml(h.reportedBy)}</td>
        <td>${escapeHtml(formatDateTime(h.reportedAt))}</td>
        <td>
          ${
            state.isAdmin || (state.user && h.reportedByUid === state.user.uid)
              ? `<button class="btn btn-danger" type="button" data-delete-hazard="${escapeHtml(h.id)}">Remove</button>`
              : '-'
          }
        </td>
      </tr>
    `
    )
    .join('');
}

function renderNewsList() {
  const container = document.getElementById('news-list');
  if (state.news.length === 0) {
    container.innerHTML = '<p style="color:#94a3b8">No news published yet.</p>';
    return;
  }

  container.innerHTML = state.news
    .map(
      (item) => `
      <article class="news-card">
        <div class="news-card-head">
          <span class="badge badge-info">${escapeHtml(item.category)} • ${escapeHtml(String(item.severity || 'info').toUpperCase())}</span>
          ${
            state.isAdmin
              ? `<button class="btn btn-danger" type="button" data-delete-news="${escapeHtml(item.id)}">Delete</button>`
              : ''
          }
        </div>
        <strong>${escapeHtml(item.title)}</strong>
        <p>${escapeHtml(item.summary)}</p>
        <small style="color:#94a3b8">${escapeHtml(item.publishedBy)} • ${escapeHtml(formatDateTime(item.publishedAt))}</small>
      </article>
    `
    )
    .join('');
}

function clearSubscriptions() {
  for (const unsub of state.unsubscribes) {
    try {
      unsub();
    } catch {
      // ignore
    }
  }
  state.unsubscribes = [];
}

function subscribeToFirestore(user, isAdmin) {
  clearSubscriptions();

  const hazardsQ = query(collection(db, 'hazards'), orderBy('reportedAt', 'desc'));
  state.unsubscribes.push(
    onSnapshot(hazardsQ, (snap) => {
      state.hazards = snap.docs.map((d) => ({ id: d.id, ...d.data() }));
      document.getElementById('stat-hazards').textContent = state.hazards.length;
      renderMap();
      renderInsertedLocationOptions();
      renderHazardsTable();
    })
  );

  const positionsQ = isAdmin
    ? query(collection(db, 'user_positions'), orderBy('reportedAt', 'desc'))
    : query(collection(db, 'user_positions'), where('userId', '==', user.uid));

  state.unsubscribes.push(
    onSnapshot(positionsQ, (snap) => {
      const rows = snap.docs.map((d) => ({ id: d.id, ...d.data() }));
      rows.sort((a, b) => (toDate(b.reportedAt)?.getTime() || 0) - (toDate(a.reportedAt)?.getTime() || 0));
      state.positions = rows;
      document.getElementById('stat-positions').textContent = state.positions.length;
      renderMap();
      renderInsertedLocationOptions();
      renderPositionsTable();
    })
  );

  const newsQ = query(collection(db, 'news'), orderBy('publishedAt', 'desc'));
  state.unsubscribes.push(
    onSnapshot(newsQ, (snap) => {
      state.news = snap.docs.map((d) => ({ id: d.id, ...d.data() }));
      document.getElementById('stat-news').textContent = state.news.length;
      renderNewsList();
    })
  );
}

map.on('click', async (event) => {
  const { lat, lng } = event.latlng;
  setPickerLocation(lat, lng, 'Picked on Map');
  const locInput = document.getElementById('hazard-location');
  if (!locInput.value.trim()) {
    const resolved = await reverseGeocodeNominatim(lat, lng);
    if (resolved && !locInput.value.trim()) {
      locInput.value = resolved;
    }
  }
});

document.getElementById('quick-fill-select').addEventListener('change', (e) => {
  const idx = e.target.value;
  if (idx === '') return;
  const chosen = getInsertedLocations()[Number(idx)];
  if (!chosen) return;
  document.getElementById('hazard-location').value = chosen.locationName;
  setPickerLocation(chosen.latitude, chosen.longitude, chosen.locationName);
  const feedback = document.getElementById('hazard-feedback');
  feedback.classList.remove('error');
  feedback.textContent = `Quick-filled coordinates from "${chosen.locationName}".`;
});

async function quickFillFromLocationInput() {
  const queryText = document.getElementById('hazard-location').value.trim();
  const feedback = document.getElementById('hazard-feedback');
  if (!queryText) {
    feedback.classList.add('error');
    feedback.textContent = 'Enter a location name first to quick-fill GPS.';
    return;
  }

  feedback.classList.remove('error');
  feedback.textContent = `Looking up GPS for "${queryText}"...`;

  const lower = queryText.toLowerCase();
  const localMatch = getInsertedLocations().find((item) =>
    item.locationName.toLowerCase().includes(lower)
  );
  if (localMatch) {
    document.getElementById('hazard-location').value = localMatch.locationName;
    setPickerLocation(localMatch.latitude, localMatch.longitude, localMatch.locationName);
    feedback.textContent = `Matched inserted location "${localMatch.locationName}".`;
    return;
  }

  try {
    const geo = await forwardGeocodeNominatim(queryText);
    if (!geo) {
      feedback.classList.add('error');
      feedback.textContent = `No GPS coordinates found for "${queryText}".`;
      return;
    }
    setPickerLocation(geo.latitude, geo.longitude, geo.locationName);
    feedback.textContent = `Quick-filled GPS from OpenStreetMap for "${queryText}".`;
  } catch {
    feedback.classList.add('error');
    feedback.textContent = 'Location lookup failed. Click map directly.';
  }
}

document.getElementById('lookup-location-btn').addEventListener('click', quickFillFromLocationInput);

document.getElementById('detect-location-btn').addEventListener('click', () => {
  const feedback = document.getElementById('hazard-feedback');
  if (!navigator.geolocation) {
    feedback.classList.add('error');
    feedback.textContent = 'Browser geolocation is not supported.';
    return;
  }
  feedback.classList.remove('error');
  feedback.textContent = 'Detecting current location...';
  navigator.geolocation.getCurrentPosition(
    async (pos) => {
      const { latitude, longitude } = pos.coords;
      const resolved = await reverseGeocodeNominatim(latitude, longitude);
      const label = resolved || `Current GPS (${latitude.toFixed(5)}, ${longitude.toFixed(5)})`;
      document.getElementById('hazard-location').value = label;
      setPickerLocation(latitude, longitude, label);
      feedback.textContent = 'Detected current GPS location.';
    },
    (err) => {
      feedback.classList.add('error');
      feedback.textContent = `Could not detect location: ${err.message}`;
    },
    { enableHighAccuracy: true, timeout: 10000 }
  );
});

document.getElementById('hazard-form').addEventListener('submit', async (e) => {
  e.preventDefault();
  if (!state.user) return;
  const feedback = document.getElementById('hazard-feedback');
  feedback.classList.remove('error');
  feedback.textContent = 'Publishing hazard to Cloud Firestore...';

  try {
    await addDoc(collection(db, 'hazards'), {
      hazardType: document.getElementById('hazard-type').value.trim(),
      locationName: document.getElementById('hazard-location').value.trim(),
      description: document.getElementById('hazard-description').value.trim(),
      latitude: Number(document.getElementById('hazard-lat').value),
      longitude: Number(document.getElementById('hazard-lng').value),
      reportedBy: document.getElementById('hazard-reporter').value.trim(),
      reportedByUid: state.user.uid,
      sourceRole: state.isAdmin ? 'admin' : 'crowd',
      reportedAt: serverTimestamp(),
    });
    feedback.textContent = 'Hazard marker saved to Cloud Firestore!';
    e.target.reset();
    document.getElementById('hazard-reporter').value =
      state.user.displayName || 'Administrator (NullDirection Ops)';
  } catch (err) {
    feedback.classList.add('error');
    feedback.textContent = err.message;
  }
});

document.getElementById('news-form').addEventListener('submit', async (e) => {
  e.preventDefault();
  if (!state.user) return;
  const feedback = document.getElementById('news-feedback');
  feedback.classList.remove('error');
  feedback.textContent = 'Publishing advisory...';

  try {
    await addDoc(collection(db, 'news'), {
      title: document.getElementById('news-title').value.trim(),
      category: document.getElementById('news-category').value.trim(),
      severity: document.getElementById('news-severity').value.trim(),
      summary: document.getElementById('news-summary').value.trim(),
      publishedBy: state.user.displayName || 'NullDirection Admin',
      publishedAt: serverTimestamp(),
    });
    feedback.textContent = 'Advisory published to Cloud Firestore!';
    e.target.reset();
  } catch (err) {
    feedback.classList.add('error');
    feedback.textContent = err.message;
  }
});

document.getElementById('hazards-tbody').addEventListener('click', async (e) => {
  const btn = e.target.closest('[data-delete-hazard]');
  if (!btn) return;
  await deleteDoc(doc(db, 'hazards', btn.dataset.deleteHazard));
});

document.getElementById('map').addEventListener('click', async (e) => {
  const btn = e.target.closest('[data-delete-hazard]');
  if (!btn) return;
  await deleteDoc(doc(db, 'hazards', btn.dataset.deleteHazard));
  map.closePopup();
});

document.getElementById('news-list').addEventListener('click', async (e) => {
  const btn = e.target.closest('[data-delete-news]');
  if (!btn) return;
  await deleteDoc(doc(db, 'news', btn.dataset.deleteNews));
});

document.getElementById('seed-demo-btn').addEventListener('click', async () => {
  if (!state.user || !state.isAdmin) return;
  const samples = [
    {
      hazardType: 'Flash Flood',
      locationName: 'Persiaran Kayangan, Seksyen 7, Shah Alam',
      description: 'Standing water ~30cm deep along left lane near commercial junction.',
      latitude: 3.0738,
      longitude: 101.4917,
      reportedBy: 'Administrator (MBSA Ops)',
      reportedByUid: state.user.uid,
      sourceRole: 'admin',
      reportedAt: serverTimestamp(),
    },
    {
      hazardType: 'Road Closure',
      locationName: 'Jalan Ilmu 1/1, UiTM Shah Alam Main Gate',
      description: 'Scheduled drainage maintenance closing outer inbound lane until 18:00.',
      latitude: 3.0698,
      longitude: 101.5037,
      reportedBy: 'MUHAMAD AMSYAR IRFAN BIN MOHD AZMI',
      reportedByUid: state.user.uid,
      sourceRole: 'admin',
      reportedAt: serverTimestamp(),
    },
  ];
  for (const h of samples) {
    await addDoc(collection(db, 'hazards'), h);
  }
  await addDoc(collection(db, 'news'), {
    title: 'Evening Thunderstorm & Flash Flood Watch — Klang Valley',
    summary: 'Heavy rainfall expected between 16:00 and 21:00. Check NullDirection hazard markers before departing.',
    category: 'Weather Alert',
    severity: 'warning',
    publishedBy: 'NullDirection Command',
    publishedAt: serverTimestamp(),
  });
});

document.getElementById('auth-toggle-btn').addEventListener('click', () => {
  state.isRegisterMode = !state.isRegisterMode;
  document.getElementById('auth-name-wrap').classList.toggle('hidden', !state.isRegisterMode);
  document.getElementById('auth-submit-btn').textContent = state.isRegisterMode
    ? 'Create Account'
    : 'Sign In';
  document.getElementById('auth-toggle-btn').textContent = state.isRegisterMode
    ? 'Switch to Sign In'
    : 'Switch to Register';
});

document.getElementById('auth-form').addEventListener('submit', async (e) => {
  e.preventDefault();
  const feedback = document.getElementById('auth-feedback');
  feedback.classList.remove('error');
  feedback.textContent = 'Authenticating...';

  const email = document.getElementById('auth-email').value.trim();
  const password = document.getElementById('auth-password').value;
  const realName = document.getElementById('auth-name').value.trim();

  try {
    if (state.isRegisterMode) {
      if (!realName) throw new Error('Full Real Name is required.');
      const cred = await createUserWithEmailAndPassword(auth, email, password);
      await updateProfile(cred.user, { displayName: realName });
      await setDoc(doc(db, 'users', cred.user.uid), {
        uid: cred.user.uid,
        realName,
        email,
        role: 'user',
        createdAt: serverTimestamp(),
      });
    } else {
      await signInWithEmailAndPassword(auth, email, password);
    }
    feedback.textContent = '';
  } catch (err) {
    feedback.classList.add('error');
    feedback.textContent = err.message;
  }
});

document.getElementById('signout-btn').addEventListener('click', () => signOut(auth));

document.querySelectorAll('.tab-btn').forEach((btn) => {
  btn.addEventListener('click', () => {
    document.querySelectorAll('.tab-btn').forEach((b) => b.classList.remove('active'));
    document.querySelectorAll('.tab-panel').forEach((p) => p.classList.remove('active'));
    btn.classList.add('active');
    document.getElementById(`tab-${btn.dataset.tab}`).classList.add('active');
  });
});

document.getElementById('position-search').addEventListener('input', renderPositionsTable);

function applyMapSearchChoice(choice) {
  document.getElementById('hazard-location').value = choice.locationName;
  setPickerLocation(choice.latitude, choice.longitude, choice.locationName);
  document.getElementById('map-search-results').classList.add('hidden');
  document.getElementById('map-search-clear').classList.remove('hidden');
}

document.getElementById('map-search-clear').addEventListener('click', () => {
  document.getElementById('map-search-input').value = '';
  document.getElementById('map-search-results').classList.add('hidden');
  document.getElementById('map-search-clear').classList.add('hidden');
});

document.getElementById('map-search-form').addEventListener('submit', async (e) => {
  e.preventDefault();
  const q = document.getElementById('map-search-input').value.trim();
  const resultsEl = document.getElementById('map-search-results');
  const clearBtn = document.getElementById('map-search-clear');
  if (!q) {
    resultsEl.classList.add('hidden');
    return;
  }

  clearBtn.classList.remove('hidden');
  resultsEl.classList.remove('hidden');
  resultsEl.innerHTML = '<div class="map-search-item">Searching locations...</div>';

  const lower = q.toLowerCase();
  const localMatches = getInsertedLocations().filter((item) =>
    item.locationName.toLowerCase().includes(lower)
  );
  let remoteMatches = [];
  try {
    remoteMatches = await searchLocationsNominatim(q);
  } catch {
    remoteMatches = [];
  }

  const seen = new Set();
  const combined = [];
  for (const item of [...localMatches, ...remoteMatches]) {
    const key = item.locationName.trim().toLowerCase();
    if (!seen.has(key)) {
      seen.add(key);
      combined.push(item);
    }
  }

  if (combined.length === 0) {
    resultsEl.innerHTML = `<div class="map-search-item">No matching locations found for "${escapeHtml(q)}".</div>`;
    return;
  }

  if (combined.length === 1) {
    applyMapSearchChoice(combined[0]);
    return;
  }

  resultsEl.innerHTML = '';
  for (const item of combined.slice(0, 6)) {
    const btn = document.createElement('button');
    btn.type = 'button';
    btn.className = 'map-search-item';
    btn.innerHTML = `<strong>${escapeHtml(item.locationName)}</strong><br><small style="color:#94a3b8">${escapeHtml(item.source)} • ${Number(item.latitude).toFixed(5)}, ${Number(item.longitude).toFixed(5)}</small>`;
    btn.addEventListener('click', () => applyMapSearchChoice(item));
    resultsEl.appendChild(btn);
  }
});

document.getElementById('export-hazards-btn').addEventListener('click', () => {
  const payload = state.hazards.map((h) => ({
    id: h.id,
    hazardType: h.hazardType,
    locationName: h.locationName,
    description: h.description,
    latitude: h.latitude,
    longitude: h.longitude,
    reportedBy: h.reportedBy,
    sourceRole: h.sourceRole,
    reportedAt: toDate(h.reportedAt)?.toISOString() || null,
  }));
  const blob = new Blob([JSON.stringify({ hazards: payload }, null, 2)], {
    type: 'application/json',
  });
  const url = URL.createObjectURL(blob);
  const a = document.createElement('a');
  a.href = url;
  a.download = 'nulldirection_hazards.json';
  a.click();
  URL.revokeObjectURL(url);
});

onAuthStateChanged(auth, async (user) => {
  const statusEl = document.getElementById('auth-status');
  const authPanel = document.getElementById('auth-panel');
  const dash = document.getElementById('dashboard-content');
  const signOutBtn = document.getElementById('signout-btn');
  const seedBtn = document.getElementById('seed-demo-btn');
  const adminNotice = document.getElementById('admin-notice');

  clearSubscriptions();

  if (!user) {
    state.user = null;
    state.isAdmin = false;
    statusEl.textContent = 'Signed Out';
    statusEl.classList.add('offline');
    authPanel.classList.remove('hidden');
    dash.classList.add('hidden');
    signOutBtn.classList.add('hidden');
    seedBtn.classList.add('hidden');
    adminNotice.classList.add('hidden');
    return;
  }

  state.user = user;
  let isAdmin = false;
  try {
    const profileSnap = await getDoc(doc(db, 'users', user.uid));
    if (profileSnap.exists() && profileSnap.data().role === 'admin') {
      isAdmin = true;
    }
  } catch {
    isAdmin = false;
  }
  state.isAdmin = isAdmin;

  statusEl.textContent = `${user.displayName || user.email} (${isAdmin ? 'Admin' : 'User'})`;
  statusEl.classList.remove('offline');
  authPanel.classList.add('hidden');
  dash.classList.remove('hidden');
  signOutBtn.classList.remove('hidden');
  seedBtn.classList.toggle('hidden', !isAdmin);
  adminNotice.classList.toggle('hidden', isAdmin);
  document.getElementById('news-form').classList.toggle('hidden', !isAdmin);
  document.getElementById('news-admin-only').classList.toggle('hidden', isAdmin);

  if (!isAdmin) {
    document.getElementById('admin-notice-text').textContent =
      `Signed in as standard user (UID: ${user.uid}). To enable full Admin controls (view all user GPS logs, publish admin hazards, and publish news), set role = "admin" on document users/${user.uid} in Cloud Firestore Console.`;
  }

  document.getElementById('hazard-reporter').value =
    user.displayName || user.email || 'Administrator (NullDirection Ops)';

  setTimeout(() => map.invalidateSize(), 100);
  subscribeToFirestore(user, isAdmin);
});
