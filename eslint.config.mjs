import js from "@eslint/js";
import { defineConfig } from "eslint/config";

const noComments = {
  meta: {
    messages: { forbidden: "Comments are not allowed." },
  },
  create(context) {
    return {
      Program() {
        for (const comment of context.sourceCode.getAllComments()) {
          context.report({ loc: comment.loc, messageId: "forbidden" });
        }
      },
    };
  },
};

export default defineConfig([
  {
    files: ["eslint.config.mjs", "mods/**/*.js", "scripts/**/*.mjs", "tests/**/*.{js,mjs}"],
    extends: [js.configs.recommended],
    linterOptions: { noInlineConfig: true },
    plugins: { project: { rules: { "no-comments": noComments } } },
    rules: {
      "no-unused-vars": ["error", { args: "all", argsIgnorePattern: "^_" }],
      "project/no-comments": "error",
    },
  },
  {
    files: ["mods/**/*.js"],
    languageOptions: { globals: { fetch: "readonly" } },
  },
  {
    files: ["scripts/**/*.mjs"],
    languageOptions: { globals: { console: "readonly" } },
  },
]);
