// Ghép React (bản production có sẵn trên máy, truyền thư mục node_modules) vào trang thử: node build-page.mjs <node_modules> <tệp ra>
import {readFileSync, writeFileSync} from "node:fs";
const [mods, out] = process.argv.slice(2);
const src = {react: "react/cjs/react.production.js", scheduler: "scheduler/cjs/scheduler.production.js",
  "react-dom": "react-dom/cjs/react-dom.production.js", "react-dom/client": "react-dom/cjs/react-dom-client.production.js"};
let js = "var process={env:{NODE_ENV:'production'}};var __d={},__c={};function require(n){if(!__c[n]){__c[n]={exports:{}};__d[n](__c[n],__c[n].exports)}return __c[n].exports}\n";
for (const [name, file] of Object.entries(src)) js += `__d[${JSON.stringify(name)}]=function(module,exports){${readFileSync(mods + "/" + file, "utf8")}\n};\n`;
js += "var React=require('react'),ReactDOMClient=require('react-dom/client');";
const page = readFileSync(new URL("page.html", import.meta.url), "utf8");
writeFileSync(out, page.replace("/*REACT*/", () => js.replaceAll("</script", "<\\/script")));
