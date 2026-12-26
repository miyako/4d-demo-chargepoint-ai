// The site draws the same base map and stations as the application, read from its own source files.
import { readFileSync } from "node:fs";
const root = "../";
export const geo = JSON.parse(readFileSync(root + "Resources/geo/peninsula.json", "utf8"));
const seeder = readFileSync(root + "Project/Sources/Classes/Seeder.4dm", "utf8");
export const stations = [...seeder.matchAll(/\["([A-Z]{3})"; "([^"]+)"; "([^"]+)"; ([\d.]+); (-[\d.]+); "(\w+)"\]/g)].map(
  ([, code, name, town, lat, lon, type]) => ({
    code, name, town, type,
    x: (Number(lon) - geo.west) * geo.kx,
    y: (geo.north - Number(lat)) * geo.ky,
  }),
);
if (stations.length !== 30) throw new Error(`Expected 30 stations in Seeder.4dm, found ${stations.length}`);
const read = (f: string) => JSON.parse(readFileSync(root + "Evidence/" + f, "utf8"));
export const tests = read("test-results.json");
export const reopen = read("reopen-results.json");
export const gui = read("gui-clicks.json");
export const dialogs = read("dialogs.json");
export const repo = "https://github.com/miyako/4d-demo-chargepoint-ai";
