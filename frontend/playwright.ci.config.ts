import { defineConfig } from "@playwright/test"
import base from "./playwright.config"

export default defineConfig({
  ...base,
  webServer: undefined,
  workers: 2,
  use: {
    baseURL: process.env.NAMI_TEST_ORIGIN,
    screenshot: "only-on-failure",
    trace: "retain-on-failure",
  },
})
