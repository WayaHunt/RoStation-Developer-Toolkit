"use strict";
// Run: node tests/test_frontend_state.cjs
// State regression checks using a minimal mocked DOM, not a browser renderer.
// No API calls, external network traffic, real keys, or third-party packages.
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");

const elements = new Map();
function element(id) {
  if (!elements.has(id)) {
    elements.set(id, {
      value: "", textContent: "", className: "",
      classList: {add() {}, remove() {}, toggle() {}},
      addEventListener() {}, scrollIntoView() {}, replaceChildren() {},
      showModal() {}, close() {},
    });
  }
  return elements.get(id);
}
const context = vm.createContext({
  document: {
    getElementById: element,
    querySelector: () => ({content: "local-test-token"}),
    querySelectorAll: () => [],
  },
  fetch: async (url) => {
    assert.equal(url, "/api/status", "Only the mocked startup status read is allowed");
    return {ok: true, json: async () => ({key_present: false})};
  },
  setTimeout: () => 0,
  clearTimeout() {},
});
const source = fs.readFileSync(path.join(__dirname, "..", "mcp", "web", "app.js"), "utf8");
vm.runInContext(source, context, {filename: "app.js"});

async function main() {
  // Replace only rendering and HTTP after application initialization. The
  // production playPlan and systemName functions remain under test unchanged.
  vm.runInContext(`
    renderStage = function() {};
    activePlan = {title: "Original", entry: "old"};
    directorWorld = {systems: [{id: "same", name: "Director system"}]};
    currentWorld = {systems: [{id: "same", name: "World analysis system"}]};
    rehearsal = {stages: ["original"]};
    request = async function() { throw new Error("Invalid scenario"); };
  `, context);

  await assert.rejects(
    vm.runInContext('playPlan({systems: []}, {entry: "invalid"})', context),
    /Invalid scenario/,
  );
  assert.equal(vm.runInContext("activePlan.title", context), "Original");
  assert.equal(vm.runInContext("rehearsal.stages[0]", context), "original");
  assert.equal(vm.runInContext("directorWorld.systems[0].name", context), "Director system");
  console.log("PASS: rejected scenario import preserves the active rehearsal");

  assert.equal(vm.runInContext('systemName("same", directorWorld)', context), "Director system");
  assert.equal(vm.runInContext('systemName("same")', context), "World analysis system");
  console.log("PASS: scenario names stay independent of a different world analysis");

  await vm.runInContext(`(async function() {
    request = async function() {
      return {plan: {title: "Validated", entry: "valid"}, stages: []};
    };
    const newWorld = {systems: [{id: "new", name: "New system"}]};
    await playPlan(newWorld, {title: "Unvalidated", entry: "wrong"});
  })()`, context);
  assert.equal(vm.runInContext("activePlan.title", context), "Validated");
  assert.equal(vm.runInContext("activePlan.entry", context), "valid");
  assert.equal(vm.runInContext("directorWorld.systems[0].name", context), "New system");
  assert.equal(vm.runInContext("currentWorld.systems[0].name", context), "World analysis system");
  console.log("PASS: successful validation commits the normalized plan and its own world");
  console.log("3 frontend state regressions passed. No browser rendering was tested.");
}
main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
