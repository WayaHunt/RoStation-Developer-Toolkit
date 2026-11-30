"use strict";
const $ = (id) => document.getElementById(id);
const token = document.querySelector('meta[name="rostation-token"]').content;
let toastTimer;
let rehearsal = null;
let activePlan = null;
let currentWorld = null;
let directorWorld = null;
let activeStage = null;
let examples = null;

function notify(message, kind = "") {
  clearTimeout(toastTimer);
  $("status").className = `toast ${kind}`;
  $("status").textContent = message;
  if (kind !== "busy") toastTimer = setTimeout(() => $("status").classList.add("hidden"), kind === "error" ? 14000 : 5000);
}
async function request(path, data) {
  const response = await fetch(path, {method: data === undefined ? "GET" : "POST",
    headers: {"X-RoStation-Token": token, ...(data === undefined ? {} : {"Content-Type": "application/json"})},
    ...(data === undefined ? {} : {body: JSON.stringify(data)})});
  const body = await response.json();
  if (!response.ok) throw new Error(body.error || "요청을 처리하지 못했습니다.");
  return body.result === undefined ? body : body.result;
}
function bindAsync(id, handler) {
  $(id).addEventListener("click", async () => {
    const button = $(id);
    if (button.disabled) return;
    button.disabled = true;
    try { await handler(); }
    catch (error) { notify(error.message || "작업을 완료하지 못했습니다.", "error"); }
    finally { button.disabled = false; }
  });
}
function jsonInput(id) {
  try { return JSON.parse($(id).value); }
  catch (_) { throw new Error("JSON을 확인하세요. Studio에서 내보낸 내용 전체를 붙여넣어야 합니다."); }
}
function download(value, name) {
  const url = URL.createObjectURL(new Blob([JSON.stringify(value, null, 2)], {type: "application/json"}));
  const link = document.createElement("a"); link.href = url; link.download = name; link.click();
  setTimeout(() => URL.revokeObjectURL(url), 1000);
}
function node(tag, cls = "", text = "") {
  const el = document.createElement(tag); if (cls) el.className = cls; if (text) el.textContent = text; return el;
}
function action(text, cls, fn) {
  const button = node("button", cls, text); button.addEventListener("click", fn); return button;
}
function details(value) {
  const el = node("details"); el.append(node("summary", "", "계산 결과 JSON 보기"), node("pre", "results-detail", JSON.stringify(value, null, 2))); return el;
}
function metric(value, label) { const el = node("div", "metric"); el.append(node("strong", "", String(value)), node("span", "", label)); return el; }
function systemName(id, world = currentWorld) { return world?.systems?.find(system => system.id === id)?.name || id; }
function values(value) { return Array.isArray(value) ? value : []; }
function activeIds(result) { return values(result.active_system_ids || result.active_systems || result.active || result.scenario?.active_system_ids); }
function impactedIds(result) { return values(result.affected_system_ids || result.newly_impacted_system_ids || result.newly_impacted || result.impacted_systems); }
function renderSimulation(result, parent, world = currentWorld) {
  const active = activeIds(result); const impacted = impactedIds(result);
  const lost = values(result.lost_capabilities);
  const stats = node("div", "metrics"); stats.append(metric(active.length, "유지되는 시스템"), metric(impacted.length, "영향받는 시스템"), metric(lost.length, "중단된 기능")); parent.append(stats);
  if (impacted.length) {
    parent.append(node("p", "", "영향을 받는 시스템")); const chips = node("div", "chips");
    impacted.forEach(id => chips.append(node("span", "chip off", systemName(typeof id === "string" ? id : id.id, world)))); parent.append(chips);
  }
  if (active.length) {
    parent.append(node("p", "", "유지되는 시스템")); const chips = node("div", "chips");
    active.forEach(id => chips.append(node("span", "chip", systemName(typeof id === "string" ? id : id.id, world)))); parent.append(chips);
  }
}
function renderWorldResult(result, title) {
  const wrap = $("world-result"); wrap.replaceChildren(); wrap.classList.remove("hidden");
  const head = node("div", "result-head"); head.append(node("h2", "", title), action("JSON 저장 ↓", "secondary", () => download(result, "RoStation-analysis.json"))); wrap.append(head);
  if (result.active_system_ids || result.active_systems || result.scenario || result.active) renderSimulation(result, wrap);
  else wrap.append(node("p", "", "각 시스템을 하나씩 중단했을 때의 영향을 비교했습니다. 아래 결과에서 시스템별 영향과 기존 문제를 확인하세요."));
  const rankings = result.ranking || result.rankings || result.failures || [];
  if (rankings.length) {
    const list = node("div", "recovery");
    rankings.slice(0, 12).forEach(item => list.append(node("p", "", `${systemName(item.system_id || item.id)} / ${item.affected_count ?? item.newly_impacted_count ?? item.impact_count ?? values(item.newly_impacted).length}개 시스템 영향`))); wrap.append(list);
  }
  wrap.append(details(result)); wrap.scrollIntoView({behavior: "smooth", block: "nearest"});
}
function stageAnalysis(id) {
  const all = rehearsal.stages || rehearsal.stage_results || [];
  return Array.isArray(all) ? all.find(s => (s.id || s.stage_id) === id) : all[id];
}
function renderStage(id) {
  activeStage = id;
  const stage = activePlan.stages.find(s => s.id === id); if (!stage) return;
  const wrap = $("director-result"); wrap.replaceChildren(); wrap.className = "card result-card";
  const head = node("div", "result-head"); head.append(node("h2", "", activePlan.title), action("시나리오 저장 ↓", "secondary", () => download(activePlan, "RoStation-director.json"))); wrap.append(head, node("p", "", activePlan.premise));
  const nav = node("div", "stage-nav");
  activePlan.stages.forEach((s, i) => nav.append(action(`${String(i + 1).padStart(2, "0")} ${s.title}`, s.id === id ? "active" : "", () => renderStage(s.id)))); wrap.append(nav);
  const body = node("div", "stage-body"); body.append(node("h3", "", stage.title), node("p", "", stage.narration));
  const objectives = node("ul"); stage.objectives.forEach(text => objectives.append(node("li", "", text))); body.append(objectives);
  const analysis = stageAnalysis(id);
  if (analysis) {
    renderSimulation(analysis.simulation || analysis.result || analysis, body, directorWorld);
    const recovery = analysis.recovery;
    const options = Array.isArray(recovery) ? recovery : recovery?.options || recovery?.candidates || recovery?.ranking || [];
    if (options.length) {
      const tip = node("div", "recovery", "한 시스템을 먼저 복구한다면");
      options.slice(0, 3).forEach(option => tip.append(node("p", "", `${systemName(option.system_id || option.restore_system_id || option.id, directorWorld)} / ${option.restored_count ?? values(option.restored_systems).length}개 시스템 회복`))); body.append(tip);
    }
  }
  const choices = node("div", "stage-choices");
  stage.choices.forEach(choice => choices.append(action(`${choice.label} ↗`, "secondary", () => renderStage(choice.next_stage_id))));
  if (!stage.choices.length) choices.append(action("처음부터 다른 선택 탐색 ↺", "primary", () => renderStage(activePlan.entry)));
  body.append(choices); wrap.append(body, node("p", "micro", "사건의 문장은 AI 또는 예제의 설계안입니다. 시스템 상태는 등록된 제공/요구 관계로 별도 계산합니다."), details(analysis || rehearsal));
}
async function playPlan(world, plan, precomputed) {
  // Commit display state only after validation succeeds. A rejected import must
  // leave the current rehearsal and its stage navigation usable.
  const validated = precomputed || await request("/api/director/rehearse", {world, plan});
  directorWorld = world;
  rehearsal = validated;
  activePlan = validated.plan || plan;
  renderStage(activePlan.entry);
  $("director-result").scrollIntoView({behavior: "smooth", block: "start"});
}
async function getExamples() { if (!examples) examples = await request("/api/examples"); return examples; }
function connectionStatus(ready) {
  $("connection-label").textContent = ready ? "API 키 연결됨" : "API 키 미연결";
  $("connection-open").classList.toggle("ready", ready);
}
function settings() { return {model: $("model").value.trim() || "gpt-6.2-sol"}; }

document.querySelectorAll(".nav").forEach(button => button.addEventListener("click", () => {
  document.querySelectorAll(".nav").forEach(n => n.classList.toggle("active", n === button));
  document.querySelectorAll(".view").forEach(view => view.classList.toggle("hidden", view.id !== `view-${button.dataset.view}`));
  $("breadcrumb").textContent = {world: "WORLD DIRECTOR", motion: "MOTION DIRECTOR", studio: "STUDIO TOOLS"}[button.dataset.view];
}));
$("connection-open").addEventListener("click", () => $("connection-dialog").showModal());
bindAsync("save-key", async () => { await request("/api/key", {key: $("api-key").value}); $("api-key").value = ""; connectionStatus(true); $("connection-dialog").close(); notify("키를 연결했습니다. 생성 버튼을 누를 때만 API 요청을 보냅니다."); });
bindAsync("clear-key", async () => { await request("/api/key/clear", {}); $("api-key").value = ""; connectionStatus(false); notify("현재 프로세스에서 키를 지웠습니다."); });
bindAsync("load-demo", async () => { const data = await getExamples(); $("world-json").value = JSON.stringify(data.world, null, 2); $("disabled").value = "grid, backup"; notify("6개 시스템으로 구성된 예제를 불러왔습니다."); });
bindAsync("simulate", async () => { const world = jsonInput("world-json"); const disabled = $("disabled").value.split(",").map(v => v.trim()).filter(Boolean); const result = await request("/api/world/simulate", {world, disabled}); currentWorld = world; renderWorldResult(result, "What-If / 영향 분석"); notify("기능 관계 계산을 완료했습니다."); });
bindAsync("resilience", async () => { const world = jsonInput("world-json"); const result = await request("/api/world/resilience", {world}); currentWorld = world; renderWorldResult(result, "Resilience / 단일 장애 비교"); notify("단일 장애별 영향을 비교했습니다."); });
bindAsync("play-demo", async () => { const data = await getExamples(); $("world-json").value = JSON.stringify(data.world, null, 2); await playPlan(data.world, data.plan); notify("예제 리허설을 시작했습니다. 선택 버튼으로 분기를 탐색하세요."); });
bindAsync("generate-world", async () => {
  if (!$("world-consent").checked) throw new Error("OpenAI로 보낼 입력과 API 사용 안내를 확인하고 체크하세요.");
  const world = jsonInput("world-json"); const prompt = $("world-prompt").value.trim(); if (!prompt) throw new Error("만들 사건의 의도를 입력하세요.");
  notify("AI가 분기를 설계하고 있습니다. 완료 후 실제 시스템 ID와 기능 관계를 검증합니다.", "busy");
  const result = await request("/api/ai/director", {world, prompt, allow_api: true, ...settings()});
  await playPlan(world, result.plan, result.rehearsal); notify(`시나리오를 생성했습니다.${usageText(result.usage)}`);
});
function usageText(usage) { return usage?.total_tokens !== undefined ? ` 사용량: ${usage.total_tokens.toLocaleString()} tokens.` : ""; }
bindAsync("generate-motion", async () => {
  if (!$("motion-consent").checked) throw new Error("OpenAI로 보낼 입력과 API 사용 안내를 확인하고 체크하세요.");
  const rig = jsonInput("rig-json"); const prompt = $("motion-prompt").value.trim(); if (!prompt) throw new Error("원하는 움직임을 설명하세요.");
  notify("리그에 맞는 관절 트랙을 설계하고 보간하고 있습니다.", "busy");
  const result = await request("/api/ai/motion", {rig, prompt, allow_api: true, ...settings()});
  const clip = result.clip; const wrap = $("motion-result"); wrap.replaceChildren(); wrap.classList.remove("hidden");
  const head = node("div", "result-head"); head.append(node("h2", "", clip.name), action("애니메이션 JSON 저장 ↓", "secondary", () => download(clip, "RoStation-animation.json"))); wrap.append(head);
  const duration = clip.frames[clip.frames.length - 1]?.time || 0; const stats = node("div", "metrics"); stats.append(metric(clip.frames.length, "키프레임"), metric(`${duration.toFixed(2)}s`, "길이"), metric(clip.loop ? "ON" : "OFF", "반복"));
  wrap.append(stats, node("p", "", "이 JSON 전체를 Studio 플러그인의 Data 탭에 붙여넣고 Import를 실행하세요. 생성된 KeyframeSequence는 Motion 탭에서 편집합니다."), action("JSON 복사", "secondary", async () => { try { await navigator.clipboard.writeText(JSON.stringify(clip)); notify("애니메이션 JSON을 복사했습니다."); } catch (_) { notify("복사 권한이 없습니다. JSON 파일로 저장해 열어주세요.", "error"); } }), details(clip));
  wrap.scrollIntoView({behavior: "smooth", block: "start"}); notify(`애니메이션을 생성했습니다.${usageText(result.usage)}`);
});
for (const [input, target] of [["world-file", "world-json"], ["rig-file", "rig-json"]]) {
  $(input).addEventListener("change", async () => {
    try { const file = $(input).files[0]; if (!file) return; if (file.size > 1000000) throw new Error("1 MB보다 작은 JSON을 사용하세요."); const text = await file.text(); JSON.parse(text); $(target).value = text; notify("JSON 파일을 불러왔습니다."); }
    catch (error) { notify(error.message, "error"); } finally { $(input).value = ""; }
  });
}
$("plan-file").addEventListener("change", async () => {
  try { const file = $("plan-file").files[0]; if (!file) return; if (file.size > 1000000) throw new Error("1 MB보다 작은 JSON을 사용하세요."); const plan = JSON.parse(await file.text()); await playPlan(jsonInput("world-json"), plan); notify("시나리오를 검증하고 불러왔습니다."); }
  catch (error) { notify(error.message, "error"); } finally { $("plan-file").value = ""; }
});
request("/api/status").then(result => connectionStatus(result.key_present)).catch(error => notify(error.message, "error"));
