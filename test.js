// node test.js
const assert = require("assert"), m = require("./Model.js")
const p = "/sys/class/power_supply/"
const bat = (n, o) => Object.entries(o).map(([k, v]) => `${p}${n}/${k}:${v}`).join("\n") + "\n"
const one = bat("BAT0", { type: "Battery", cycle_count: 900, energy_full: 23251000, energy_full_design: 37130000 })
let h = m.parseHealth(bat("AC0", { type: "Mains" }) + one + bat("hid-mouse", { type: "Battery", scope: "Device", energy_full: 1, energy_full_design: 9e9 }))
assert.strictEqual(Math.round(h.percent), 63); assert.strictEqual(h.cycles, 900)
h = m.parseHealth(bat("BAT1", { type: "Battery", charge_full: 4000000, charge_full_design: 5000000, voltage_min_design: 10000000 }))
assert.strictEqual(h.full, 40); assert.strictEqual(h.percent, 80); assert.strictEqual(h.cycles, 0)
assert.strictEqual(m.parseHealth(one + bat("BAT1", { type: "Battery", cycle_count: 5, energy_full: 37130000, energy_full_design: 37130000 })).cycles, 900)
assert.strictEqual(m.parseHealth(bat("BAT0", { type: "Battery", energy_full: 52e6, energy_full_design: 50e6 })).percent, 100)
for (const bad of ["", "junk", bat("BAT0", { type: "Battery" })]) assert.strictEqual(m.parseHealth(bad), null)
assert.deepStrictEqual([100, 80, 79, 60, 59].map(m.healthGrade), ["good", "good", "worn", "worn", "poor"])
const head = "\n  PID USER PR NI VIRT RES SHR S %CPU %MEM TIME+ COMMAND\n", row = (id, cpu, n) => ` ${id} r 20 0 1 1 1 S ${cpu} 1.0 0:00.1 ${n}\n`
const top = "4\nx" + head + row(1, 400, "old") + "\ny" + head + row(1, 20, "brave") + row(2, 60, "brave") + row(3, 40, "Web Content") + row(4, 90, "top") + row(5, 0, "idle") + row(6, 4, "constructor")
assert.deepStrictEqual(m.busyApps(top, 3), [{ name: "brave", share: 20 }, { name: "Web Content", share: 10 }, { name: "constructor", share: 1 }])
assert.deepStrictEqual(m.busyApps("", 3), [])
for (const bad of ["", "{", "null", "3"]) assert.deepStrictEqual(m.parseUsage(bad), {})
const chart = m.usageChart(m.parseUsage('{"7200":{"level":80,"used":2,"screen":60}}'), 7300)
assert.strictEqual(chart.columns[23].level, 80); assert.strictEqual(chart.used, 2)
console.log("ok")
