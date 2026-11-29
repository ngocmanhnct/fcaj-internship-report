/*
 * Giao diện chat – Trợ lý hỏi đáp tài liệu nội bộ (FCAJ Workshop)
 * Gửi câu hỏi tới HTTP API (POST /ask), hiển thị câu trả lời và danh sách nguồn.
 * Phần mở rộng (mục 5.9): đăng nhập Amazon Cognito, phản hồi 👍/👎, ngày hiệu lực của nguồn.
 */

// 1. Địa chỉ API: thay bằng Invoke URL của HTTP API (Phần 2) và thêm "/ask" ở cuối.
//    window.RAG_API_URL chỉ dùng khi kiểm thử tự động; triển khai thật thì sửa dòng dưới.
//    Bản mở rộng cho API đi chung domain qua CloudFront nên chỉ cần "/ask".
const API_URL =
  window.RAG_API_URL || "https://<api-id>.execute-api.ap-southeast-2.amazonaws.com/ask";

// [Mở rộng] Đăng nhập bằng Amazon Cognito. Để trống hai dòng này thì không cần đăng nhập (bản cơ bản).
const COGNITO_DOMAIN = "";    // ví dụ https://rag-anycompany-ten.auth.ap-southeast-2.amazoncognito.com
const COGNITO_CLIENT_ID = ""; // App client ID của user pool

const AUTH_ENABLED = Boolean(COGNITO_DOMAIN && COGNITO_CLIENT_ID);
const FEEDBACK_URL = API_URL.replace(/\/ask$/, "/feedback"); // Route POST /feedback chỉ có ở bản mở rộng
const REDIRECT_URI = window.location.origin + "/";
const TOKEN_KEY = "rag.tokens";
const PKCE_KEY = "rag.pkce";

const MAX_CHARS = 500;                  // Khớp giới hạn trong Lambda
const REQUEST_TIMEOUT_MS = 30000;       // HTTP API chờ tích hợp tối đa 30 giây
const RETRY_STATUSES = [429, 503, 504]; // Lỗi tạm thời: tự thử lại một lần
const RETRY_DELAY_MS = 1500;

const els = {
  form: document.getElementById("ask-form"),
  input: document.getElementById("question"),
  submit: document.getElementById("submit"),
  counter: document.getElementById("counter"),
  conversation: document.getElementById("conversation"),
  emptyState: document.getElementById("empty-state"),
  banner: document.getElementById("config-banner"),
  userBar: document.getElementById("user-bar"),
  userInfo: document.getElementById("user-info"),
  loginCard: document.getElementById("login-card"),
  loginMessage: document.getElementById("login-message"),
};

let busy = false;

// Nhắc cấu hình nếu vẫn còn địa chỉ mẫu.
if (API_URL.includes("<api-id>")) {
  els.banner.hidden = false;
}

// 2. Bộ đếm ký tự và phím Enter để gửi.
els.input.addEventListener("input", updateCounter);
els.input.addEventListener("keydown", (event) => {
  // isComposing: đang gõ dấu tiếng Việt (Telex/VNI) thì Enter chưa phải lệnh gửi.
  if (event.key === "Enter" && !event.shiftKey && !event.isComposing) {
    event.preventDefault();
    els.form.requestSubmit();
  }
});

// Bấm câu hỏi mẫu thì gửi luôn.
document.querySelectorAll("[data-question]").forEach((button) => {
  button.addEventListener("click", () => {
    els.input.value = button.dataset.question;
    updateCounter();
    els.form.requestSubmit();
  });
});

document.getElementById("login").addEventListener("click", login);
document.getElementById("logout").addEventListener("click", logout);
initAuth();

// 3. Gửi câu hỏi.
els.form.addEventListener("submit", async (event) => {
  event.preventDefault();
  if (busy) return;

  const question = els.input.value.trim();
  if (!question) {
    els.input.focus();
    return;
  }
  if (question.length > MAX_CHARS) {
    showMessage(renderError(`Câu hỏi tối đa ${MAX_CHARS} ký tự.`));
    return;
  }

  if (els.emptyState) {
    els.emptyState.remove();
    els.emptyState = null;
  }
  showMessage(renderUser(question));
  els.input.value = "";
  updateCounter();

  const pending = showMessage(renderPending());
  setBusy(true);
  const startedAt = performance.now();
  try {
    const data = await askWithRetry(question);
    pending.replaceWith(renderAnswer(data, performance.now() - startedAt, question));
  } catch (error) {
    pending.replaceWith(renderError(error.message));
  } finally {
    setBusy(false);
    scrollToEnd();
    els.input.focus();
  }
});

async function askWithRetry(question) {
  try {
    return await ask(question);
  } catch (error) {
    if (!error.retryable) throw error;
    await sleep(RETRY_DELAY_MS);
    return ask(question);
  }
}

// 4. Gọi API. Mọi lỗi được đổi thành thông báo tiếng Việt dễ hiểu.
async function ask(question) {
  const { response, data } = await postJson(API_URL, { question });
  if (response.ok) return data;

  // data.error là thông báo tiếng Việt do Lambda trả về; lỗi từ API Gateway hay WAF thì dùng mặc định.
  const message = data.error || defaultMessage(response.status);
  // Hết lượt hỏi trong ngày (code DAILY_LIMIT) thì thử lại cũng vô ích.
  const retryable = RETRY_STATUSES.includes(response.status) && data.code !== "DAILY_LIMIT";
  throw makeError(message, retryable);
}

async function postJson(url, payload) {
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), REQUEST_TIMEOUT_MS);
  const headers = { "Content-Type": "application/json" };
  const tokens = currentTokens();
  if (AUTH_ENABLED && tokens) headers.Authorization = `Bearer ${tokens.access}`;

  let response;
  try {
    response = await fetch(url, {
      method: "POST",
      headers,
      body: JSON.stringify(payload),
      signal: controller.signal,
    });
  } catch (error) {
    const message =
      error.name === "AbortError"
        ? "Hệ thống phản hồi quá lâu, vui lòng thử lại."
        : "Không kết nối được tới máy chủ. Kiểm tra mạng rồi thử lại.";
    throw makeError(message, false);
  } finally {
    clearTimeout(timer);
  }

  let data = {};
  try {
    data = await response.json();
  } catch {
    // Body không phải JSON (ví dụ lỗi do API Gateway hay WAF trả về): dùng thông báo mặc định.
  }

  // [Mở rộng] Token hết hạn hoặc không hợp lệ: xóa token, mời đăng nhập lại.
  if (AUTH_ENABLED && response.status === 401) {
    sessionStorage.removeItem(TOKEN_KEY);
    showLogin("Phiên đăng nhập đã hết hạn, vui lòng đăng nhập lại.");
  }
  return { response, data };
}

function defaultMessage(status) {
  if (status === 400) return "Câu hỏi chưa hợp lệ, vui lòng kiểm tra lại.";
  if (status === 401) return "Phiên đăng nhập đã hết hạn, vui lòng đăng nhập lại.";
  if (status === 403) return "Yêu cầu bị chặn. Nếu bạn vừa gửi quá nhiều câu hỏi, hãy đợi vài phút rồi thử lại.";
  if (status === 429) return "Bạn gửi câu hỏi hơi nhanh, vui lòng đợi vài giây rồi thử lại.";
  if (status >= 500) return "Hệ thống đang gặp lỗi, vui lòng thử lại sau.";
  return `Có lỗi xảy ra (mã ${status}).`;
}

// 5. [Mở rộng] Đăng nhập Amazon Cognito theo luồng Authorization Code + PKCE.
//    Trang tĩnh không giữ được client secret, nên dùng PKCE: trình duyệt tự sinh một chuỗi bí mật
//    (code_verifier), chỉ gửi bản băm của nó khi chuyển sang trang đăng nhập, rồi gửi bản gốc khi đổi
//    code lấy token. Kẻ chặn được code mà không có code_verifier thì không đổi được token.
async function initAuth() {
  if (!AUTH_ENABLED) return;
  const params = new URLSearchParams(window.location.search);
  if (params.has("code")) {
    await exchangeCode(params.get("code"), params.get("state"));
    window.history.replaceState(null, "", REDIRECT_URI); // xóa ?code=... khỏi thanh địa chỉ
  } else if (params.has("error")) {
    window.history.replaceState(null, "", REDIRECT_URI);
  }
  if (currentTokens()) showUser();
  else showLogin();
}

async function login() {
  const verifier = randomString(64);
  const state = randomString(24);
  sessionStorage.setItem(PKCE_KEY, JSON.stringify({ verifier, state }));
  const url = new URL(`${COGNITO_DOMAIN}/oauth2/authorize`);
  url.search = new URLSearchParams({
    response_type: "code",
    client_id: COGNITO_CLIENT_ID,
    redirect_uri: REDIRECT_URI,
    scope: "openid email profile",
    state,
    code_challenge: await sha256Base64Url(verifier),
    code_challenge_method: "S256",
  }).toString();
  window.location.assign(url.toString());
}

async function exchangeCode(code, state) {
  const saved = JSON.parse(sessionStorage.getItem(PKCE_KEY) || "{}");
  sessionStorage.removeItem(PKCE_KEY);
  if (!saved.verifier || saved.state !== state) return; // state lệch: có thể là request giả mạo, bỏ qua

  try {
    const response = await fetch(`${COGNITO_DOMAIN}/oauth2/token`, {
      method: "POST",
      headers: { "Content-Type": "application/x-www-form-urlencoded" },
      body: new URLSearchParams({
        grant_type: "authorization_code",
        client_id: COGNITO_CLIENT_ID,
        code,
        redirect_uri: REDIRECT_URI,
        code_verifier: saved.verifier,
      }),
    });
    if (!response.ok) return;
    const tokens = await response.json();
    // Chỉ giữ trong sessionStorage: đóng tab là mất, không lưu refresh token.
    sessionStorage.setItem(TOKEN_KEY, JSON.stringify({
      access: tokens.access_token,
      id: tokens.id_token,
      expiresAt: Date.now() + tokens.expires_in * 1000,
    }));
  } catch {
    // Lỗi mạng: người dùng bấm Đăng nhập lại là được.
  }
}

function logout() {
  sessionStorage.removeItem(TOKEN_KEY);
  const url = new URL(`${COGNITO_DOMAIN}/logout`);
  url.search = new URLSearchParams({ client_id: COGNITO_CLIENT_ID, logout_uri: REDIRECT_URI }).toString();
  window.location.assign(url.toString());
}

function currentTokens() {
  try {
    const tokens = JSON.parse(sessionStorage.getItem(TOKEN_KEY) || "null");
    if (tokens && tokens.access && tokens.expiresAt > Date.now() + 30000) return tokens;
  } catch {
    // Dữ liệu hỏng: coi như chưa đăng nhập.
  }
  return null;
}

function showLogin(message) {
  els.loginCard.hidden = false;
  els.loginMessage.textContent = message || "";
  els.loginMessage.hidden = !message;
  els.conversation.hidden = true;
  els.form.hidden = true;
  els.userBar.hidden = true;
}

function showUser() {
  // Chỉ để hiển thị: vai trò thật do API Gateway và Lambda kiểm tra từ token, không dựa vào đoạn này.
  const claims = decodeJwt(currentTokens().id);
  const groups = claims["cognito:groups"] || [];
  const role = groups.includes("quan-ly") ? "Quản lý" : "Nhân viên";
  els.userInfo.textContent = `${claims.email || "Đã đăng nhập"} · ${role}`;
  els.userBar.hidden = false;
  els.loginCard.hidden = true;
  els.conversation.hidden = false;
  els.form.hidden = false;
}

function decodeJwt(token) {
  try {
    const part = token.split(".")[1].replace(/-/g, "+").replace(/_/g, "/");
    const bytes = Uint8Array.from(atob(part), (c) => c.charCodeAt(0));
    return JSON.parse(new TextDecoder().decode(bytes));
  } catch {
    return {};
  }
}

function randomString(length) {
  const bytes = crypto.getRandomValues(new Uint8Array(length));
  return Array.from(bytes, (b) => "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~"[b % 66]).join("");
}

async function sha256Base64Url(text) {
  const digest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(text));
  return btoa(String.fromCharCode(...new Uint8Array(digest)))
    .replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

// 6. Hiển thị. Luôn dùng textContent, không dùng innerHTML, để nội dung trả về
//    không thể chèn mã HTML/JavaScript vào trang (chống XSS).
function renderUser(text) {
  const article = element("article", "message user");
  const p = element("p");
  p.textContent = text;
  article.append(p);
  return article;
}

function renderPending() {
  const article = element("article", "message bot pending");
  const p = element("p");
  p.textContent = "Đang tìm trong tài liệu";
  p.append(element("span", "dots"));
  article.append(p);
  return article;
}

function renderAnswer(data, elapsedMs, question) {
  const article = element("article", data.blocked ? "message bot blocked" : "message bot");
  const answer = element("p", "answer");
  answer.textContent = data.answer || "Chưa có câu trả lời.";
  article.append(answer);

  const sources = Array.isArray(data.sources) ? data.sources : [];
  if (sources.length > 0) {
    const box = element("div", "sources");
    const title = element("p", "sources-title");
    title.textContent = `Nguồn (${sources.length})`;
    const list = element("ul");
    for (const source of sources) {
      const item = element("li");
      const details = element("details");
      const summary = element("summary");
      summary.textContent = source.file || "Tài liệu";
      // [Mở rộng] Ngày hiệu lực giúp người đọc nhận ra tài liệu cũ.
      if (source.effectiveDate) {
        const date = element("span", "effective");
        date.textContent = ` · hiệu lực từ ${formatDate(source.effectiveDate)}`;
        summary.append(date);
      }
      const excerpt = element("p", "excerpt");
      excerpt.textContent = source.excerpt || "";
      details.append(summary, excerpt);
      item.append(details);
      list.append(item);
    }
    box.append(title, list);
    article.append(box);
  }

  const meta = element("p", "meta");
  meta.textContent = `Trả lời trong ${(elapsedMs / 1000).toFixed(1)} giây`;
  article.append(meta);

  if (AUTH_ENABLED && data.requestId) article.append(renderFeedback(data, question));
  return article;
}

// [Mở rộng] Nút 👍/👎. Chấm 👎 thì gửi kèm câu hỏi và câu trả lời để người vận hành xem lại.
function renderFeedback(data, question) {
  const box = element("div", "feedback");
  const label = element("span");
  label.textContent = "Câu trả lời có hữu ích không?";
  box.append(label);
  for (const [rating, text, title] of [["up", "👍", "Hữu ích"], ["down", "👎", "Chưa đúng"]]) {
    const button = element("button", "feedback-button");
    button.type = "button";
    button.textContent = text;
    button.title = title;
    button.setAttribute("aria-label", title);
    button.addEventListener("click", async () => {
      box.querySelectorAll("button").forEach((b) => { b.disabled = true; });
      const payload = { requestId: data.requestId, rating };
      if (rating === "down") Object.assign(payload, { question, answer: data.answer || "" });
      try {
        const { response } = await postJson(FEEDBACK_URL, payload);
        label.textContent = response.ok ? "Cảm ơn bạn đã phản hồi." : "Chưa gửi được phản hồi, vui lòng thử lại sau.";
      } catch {
        label.textContent = "Chưa gửi được phản hồi, vui lòng thử lại sau.";
      }
    });
    box.append(button);
  }
  return box;
}

function renderError(message) {
  const article = element("article", "message error");
  article.setAttribute("role", "alert");
  const p = element("p");
  p.textContent = message;
  article.append(p);
  return article;
}

// 7. Tiện ích nhỏ.
function showMessage(node) {
  els.conversation.append(node);
  scrollToEnd();
  return node;
}

function scrollToEnd() {
  const last = els.conversation.lastElementChild;
  if (last) last.scrollIntoView({ block: "end", behavior: "smooth" });
}

function setBusy(value) {
  busy = value;
  els.submit.disabled = value;
  els.submit.textContent = value ? "Đang trả lời…" : "Gửi câu hỏi";
}

function updateCounter() {
  els.counter.textContent = `${els.input.value.length}/${MAX_CHARS}`;
}

function formatDate(value) {
  const [year, month, day] = String(value).split("-");
  return day && month && year ? `${day}/${month}/${year}` : String(value);
}

function element(tag, className) {
  const node = document.createElement(tag);
  if (className) node.className = className;
  return node;
}

function makeError(message, retryable) {
  const error = new Error(message);
  error.retryable = retryable;
  return error;
}

function sleep(ms) {
  return new Promise((resolve) => setTimeout(resolve, ms));
}
