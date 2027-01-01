import { defineConfig } from "cf/config";

export default defineConfig({
  worker: {
    name: "rutilus-site",
    entrypoint: "./.rutilus/entry.ts",
    compatibilityDate: "2026-12-01",
    domains: ["rutilus.dev"],
  },
});
