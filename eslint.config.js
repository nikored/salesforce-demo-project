const lwcConfig = require("@salesforce/eslint-config-lwc");
const jest = require("eslint-plugin-jest");

module.exports = [
  ...lwcConfig.configs.recommended,
  {
    files: ["**/__tests__/**/*.js"],
    plugins: { jest },
    languageOptions: { globals: jest.environments.globals.globals },
    rules: {
      ...jest.configs.recommended.rules,
      // Timers are fine in tests (flushPromises); the rule targets components.
      "@lwc/lwc/no-async-operation": "off",
    },
  },
];
