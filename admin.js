?variant="standard" id="73184" title="Complete corrected admin.js"}
```javascript
let db = null, allStudents = [], allRecords = [], sessions = [];

const $ = id => document.getElementById(id);

function say(id, t, kind = "") {
    const e = $(id);
    if (!e) return;
    e.textContent = t;
    e.className = "message " + kind;
}

function sessionTitle(s) {
    return s.session_title || s.title || "Untitled session";
}

function initDb() {
    if (
        !window.supabase ||
        !window.APP_CONFIG?.SUPABASE_PUBLISHABLE_KEY ||
        window.APP_CONFIG.SUPABASE_PUBLISHABLE_KEY.includes("PASTE_")
    ) {
        say("loginMessage", "Set the Supabase publishable key in config.js.", "error");
        return false;
    }

    db = window.supabase.createClient(
        window.APP_CONFIG.SUPABASE_URL,
        window.APP_CONFIG.SUPABASE_PUBLISHABLE_KEY
    );

    return true;
}

async function login() {
    if (!db && !initDb()) return;

    const { data, error } = await db.auth.signInWithPassword({
        email: $("adminEmail").value.trim(),
        password: $("adminPassword").value
    });

    if (error) {
        say("loginMessage", error.message, "error");
        return;
    }

    await checkAdmin(data.user);
}

async function checkAdmin(user) {
    const { data, error } = await db
        .from("attendance_admins")
        .select("user_id")
        .eq("user_id", user.id)
        .maybeSingle();

    if (error || !data) {
        await db.auth.signOut();
        say("loginMessage", "This account is not registered as an attendance administrator.", "error");
        return;
    }

    $("loginPanel").classList.add("hidden");
    $("dashboard").classList.remove("hidden");

    await loadDashboard();
}

async function loadDashboard() {
    const [s, r, a] = await Promise.all([
        db.from("attendance_students")
            .select("*")
            .order("index_number"),

        db.from("attendance_records")
            .select(`
                *,
                attendance_students(full_name,index_number),
                attendance_sessions(title,session_title,venue_name,latitude,longitude)
            `)
            .order("submitted_at", { ascending: false }),

        db.from("attendance_sessions")
            .select("*")
            .order("created_at", { ascending: false })
    ]);

    if (s.error || r.error || a.error) {
        say("sessionMessage", (s.error || r.error || a.error).message, "error");
        return;
    }

    allStudents = s.data || [];
    allRecords = r.data || [];
    sessions = a.data || [];

    $("totalStudents").textContent = allStudents.length;

    fillSessions();
    renderRecords();
    updateStats();

    const active = sessions.find(x => x.is_open);

    $("sessionState").textContent = active ? "SESSION OPEN" : "NO ACTIVE SESSION";

    $("closeSession").classList.toggle("hidden", !active);

    $("activeSessionLabel").textContent = active
        ? `${sessionTitle(active)} · ${active.venue_name}`
        : (sessions.length ? sessionTitle(sessions[0]) : "No session created yet");
}

function fillSessions() {
    const sel = $("sessionFilter");

    sel.innerHTML =
        '<option value="">Latest session</option>' +
        sessions.map(s =>
            `<option value="${esc(s.id)}">
                ${esc(sessionTitle(s))} — ${new Date(s.created_at).toLocaleDateString()}
            </option>`
        ).join("");
}

function updateStats() {
    const sid = $("sessionFilter").value || sessions[0]?.id;

    const present = allRecords.filter(r => r.session_id === sid).length;
    const total = allStudents.length;

    $("totalPresent").textContent = present;
    $("totalAbsent").textContent = Math.max(0, total - present);

    $("attendanceRate").textContent =
        total ? Math.round(present / total * 100) + "%" : "0%";
}

function esc(s) {
    return String(s ?? "").replace(/[&<>"']/g, c => ({
        "&": "&amp;",
        "<": "&lt;",
        ">": "&gt;",
        '"': "&quot;",
        "'": "&#39;"
    }[c]));
}

function renderRecords() {
    const sid = $("sessionFilter").value || sessions[0]?.id;
    const q = $("searchRecords").value.toLowerCase();

    const rec = allRecords.filter(r =>
        (!sid || r.session_id === sid) &&
        (`${r.attendance_students?.full_name || ""} ${r.attendance_students?.index_number || ""}`)
            .toLowerCase().includes(q)
    );

    $("recordsBody").innerHTML = rec.length
        ? rec.map(r => `
            <tr>
                <td><b>${esc(r.attendance_students?.full_name)}</b></td>
                <td>${esc(r.attendance_students?.index_number?.slice(0, 4) || "")}••••••</td>
                <td><span class="status-badge">PRESENT</span></td>
                <td>${r.submitted_at ? new Date(r.submitted_at).toLocaleString() : "—"}</td>
                <td>${Number.isFinite(Number(r.distance_m)) ? Math.round(Number(r.distance_m)) + " m" : "—"}</td>
                <td>
                    ${r.selfie_path
                        ? `<button class="tiny" data-selfie="${esc(r.selfie_path)}">View</button>`
                        : "Pending"}
                </td>
            </tr>
        `).join("")
        : '<tr><td colspan="6">No attendance records for this session.</td></tr>';

    $("recordCount").textContent = `${rec.length} attendance record(s)`;

    $("recordsBody").querySelectorAll("[data-selfie]").forEach(b => {
        b.addEventListener("click", () => viewSelfie(b.dataset.selfie));
    });
}

async function viewSelfie(path) {
    const { data, error } = await db.storage
        .from("attendance-selfies")
        .createSignedUrl(path, 90);

    if (error) {
        alert(error.message);
        return;
    }

    window.open(data.signedUrl, "_blank", "noopener");
}

async function useLocation() {
    if (!navigator.geolocation) {
        say("sessionMessage", "Geolocation is not supported on this device.", "error");
        return;
    }

    say("sessionMessage", "Getting this device's location…");

    navigator.geolocation.getCurrentPosition(
        p => {
            $("venueLat").value = p.coords.latitude;
            $("venueLng").value = p.coords.longitude;

            say(
                "sessionMessage",
                `Coordinates captured (accuracy ±${Math.round(p.coords.accuracy)} m). Confirm they are the actual attendance venue.`,
                "success"
            );
        },
        e => say("sessionMessage", e.message, "error"),
        { enableHighAccuracy: true, timeout: 20000 }
    );
}

async function createSession() {
    const title = $("sessionTitleInput").value.trim();
    const venue = $("venueName").value.trim();

    const latText = $("venueLat").value.trim();
    const lngText = $("venueLng").value.trim();

    const lat = Number(latText);
    const lng = Number(lngText);
    const radius = Number($("radius").value);

    if (
        !title ||
        !venue ||
        latText === "" ||
        lngText === "" ||
        !Number.isFinite(lat) ||
        !Number.isFinite(lng) ||
        lat < -90 || lat > 90 ||
        lng < -180 || lng > 180 ||
        !Number.isFinite(radius) ||
        radius <= 0
    ) {
        say(
            "sessionMessage",
            "Enter a valid session title, venue, coordinates and radius.",
            "error"
        );
        return;
    }

    const { data: { user }, error: userError } = await db.auth.getUser();

    if (userError || !user) {
        say("sessionMessage", "Administrator login could not be verified. Please log in again.", "error");
        return;
    }

    // Close any previously open attendance session.
    const { error: closeError } = await db
        .from("attendance_sessions")
        .update({
            is_open: false,
            closed_at: new Date().toISOString()
        })
        .eq("is_open", true);

    if (closeError) {
        say("sessionMessage", closeError.message, "error");
        return;
    }

    // Create one general attendance session for the entire class.
    const { error: insertError } = await db
        .from("attendance_sessions")
        .insert({
            title: title,
            session_title: title,
            course_code: "GENERAL",
            venue_name: venue,
            latitude: lat,
            longitude: lng,
            radius_m: radius,
            is_open: true,
            created_by: user.id
        });

    if (insertError) {
        say("sessionMessage", insertError.message, "error");
        return;
    }

    $("sessionTitleInput").value = "";

    say("sessionMessage", "General class attendance session opened successfully.", "success");

    await loadDashboard();
}

async function closeSession() {
    const active = sessions.find(s => s.is_open);

    if (!active) return;

    const { error } = await db
        .from("attendance_sessions")
        .update({
            is_open: false,
            closed_at: new Date().toISOString()
        })
        .eq("id", active.id);

    if (error) {
        say("sessionMessage", error.message, "error");
    } else {
        say("sessionMessage", "Attendance session closed.", "success");
        await loadDashboard();
    }
}

function exportCsv() {
    const sid = $("sessionFilter").value || sessions[0]?.id;

    const rows = allRecords.filter(r => !sid || r.session_id === sid);

    const lines = [
        [
            "Student Name",
            "Index Number",
            "Programme",
            "Level",
            "Attendance",
            "Submitted At",
            "Distance (m)"
        ],
        ...rows.map(r => [
            r.attendance_students?.full_name,
            r.attendance_students?.index_number,
            "BSc Entrepreneurship Education",
            "100",
            "Present",
            r.submitted_at,
            Math.round(Number(r.distance_m) || 0)
        ])
    ];

    const csv = lines.map(row =>
        row.map(v => '"' + String(v ?? "").replace(/"/g, '""') + '"').join(",")
    ).join("\r\n");

    const a = document.createElement("a");

    a.href = URL.createObjectURL(
        new Blob([csv], { type: "text/csv" })
    );

    a.download = "USTED_Entrepreneurship_L100_Attendance.csv";
    a.click();

    URL.revokeObjectURL(a.href);
}

$("loginButton").addEventListener("click", login);

$("logoutButton").addEventListener("click", async () => {
    await db.auth.signOut();
    location.reload();
});

$("useMyLocation").addEventListener("click", useLocation);
$("createSession").addEventListener("click", createSession);
$("closeSession").addEventListener("click", closeSession);
$("exportCsv").addEventListener("click", exportCsv);

$("searchRecords").addEventListener("input", renderRecords);

$("sessionFilter").addEventListener("change", () => {
    renderRecords();
    updateStats();
});

if (initDb()) {
    db.auth.getSession().then(({ data }) => {
        if (data.session) {
            checkAdmin(data.session.user);
        }
    });
}
```
