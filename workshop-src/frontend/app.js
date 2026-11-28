/*
 * Giao diện chat – Trợ lý hỏi đáp tài liệu nội bộ (FCAJ Workshop)
 * Gửi câu hỏi tới HTTP API (POST /ask), hiển thị câu trả lời và danh sách nguồn.
 */

// 1. Địa chỉ API: thay bằng Invoke URL của HTTP API (Phần 2) và thêm "/ask" ở cuối.
//    window.RAG_API_URL chỉ dùng khi kiểm thử tự động; triển khai thật thì sửa dòng dưới.
const API_URL =
  window.RAG_API_URL || "https://<api-id>.execute-api.ap-southeast-2.amazonaws.com/ask";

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
    pending.replaceWith(renderAnswer(data, performance.now() - startedAt));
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
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), REQUEST_TIMEOUT_MS);

  let response;
  try {
    response = await fetch(API_URL, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ question }),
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
    // Body không phải JSON (ví dụ lỗi do API Gateway trả về): dùng thông báo mặc định.
  }

  if (response.ok) return data;

  // data.error là thông báo tiếng Việt do Lambda trả về; lỗi từ API Gateway thì dùng mặc định.
  const message = data.error || defaultMessage(response.status);
  throw makeError(message, RETRY_STATUSES.includes(response.status));
}

function defaultMessage(status) {
  if (status === 400) return "Câu hỏi chưa hợp lệ, vui lòng kiểm tra lại.";
  if (status === 429) return "Bạn gửi câu hỏi hơi nhanh, vui lòng đợi vài giây rồi thử lại.";
  if (status >= 500) return "Hệ thống đang gặp lỗi, vui lòng thử lại sau.";
  return `Có lỗi xảy ra (mã ${status}).`;
}

// 5. Hiển thị. Luôn dùng textContent, không dùng innerHTML, để nội dung trả về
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

function renderAnswer(data, elapsedMs) {
  const article = element("article", "message bot");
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
  return article;
}

function renderError(message) {
  const article = element("article", "message error");
  article.setAttribute("role", "alert");
  const p = element("p");
  p.textContent = message;
  article.append(p);
  return article;
}

// 6. Tiện ích nhỏ.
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
