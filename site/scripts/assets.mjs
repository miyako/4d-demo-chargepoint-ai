// Copies the sample PDFs printed by the running 4D application into the site.
import { cpSync } from "node:fs";
cpSync("../docs/samples", "public/samples", { recursive: true });
