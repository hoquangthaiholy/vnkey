// Trang thử cho Safari thật, do NGƯỜI DÙNG gõ: S=<thư mục tạm> node server.mjs. Chỉ nghe ở máy này.
// Mở trang thì đổi sang bản VNKey thử (mỗi lần sửa chữ dùng một mức nghỉ khác nhau); 10 phút sau tự trả bản thường.
import http from "node:http"; import {readFileSync, writeFileSync} from "node:fs"; import {execSync} from "node:child_process";
const S = process.env.S, root = new URL("../..", import.meta.url).pathname; let n = 0, timer;
const sh = c => { try { execSync(c, {stdio: "ignore"}); } catch {} };
const restore = () => { clearTimeout(timer); timer = null; sh(`pkill -f "${S}/VNKeyTest.app"`); sh(`sleep 0.5; open -g "${root}build/VNKey.app"`); console.log(new Date().toISOString(), "trả bản thường"); };
const start = () => { clearTimeout(timer); if (!timer) { sh(`pkill -f "${root}build/VNKey.app/Contents/MacOS/VNKey"`); sh(`sleep 0.5; open -n -g "${S}/VNKeyTest.app" --args -paceDelete 0,5,15 -learnUsage NO -clipboardEnabled NO -settingsSync NO -debugLog YES`); console.log(new Date().toISOString(), "bật bản thử"); } timer = setTimeout(restore, 600000); };
http.createServer((q, r) => {
  if (q.method === "POST" && q.url === "/log") { let b = ""; q.on("data", d => b += d).on("end", () => { writeFileSync(`${S}/safari-${++n}.json`, b); console.log("log", n, b.length); r.end("ok"); }); return; }
  if (q.url.startsWith("/?") || q.url === "/") { start(); r.setHeader("content-type", "text/html; charset=utf-8"); r.end(readFileSync(S + "/page.html")); return; }
  if (q.url === "/restore") { restore(); r.end("ok"); return; }
  r.statusCode = 404; r.end();
}).listen(8765, "127.0.0.1", () => console.log("sẵn sàng"));
process.on("SIGTERM", () => { if (timer) restore(); process.exit(0); });
