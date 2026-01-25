import js from "@eslint/js";
import pluginVue from "eslint-plugin-vue";
import eslintConfigPrettier from "eslint-config-prettier";

export default [
    {
        ignores: [
            "vendor/**",
            "public/**",
            "node_modules/**",
            "storage/**",
            "bootstrap/ssr/**",
            "build/**",
            "dist/**",
            ".idea/**",
        ],
    },
    // Configuración base de JS
    js.configs.recommended,

    // Configuración de Vue (Strict mode for better code quality)
    ...pluginVue.configs["flat/strongly-recommended"],

    // Desactivar reglas de formato que chocan con Prettier
    eslintConfigPrettier,

    {
        files: ["resources/**/*.{js,vue}"],
        rules: {
            // Strictness rules
            "vue/multi-word-component-names": "error",
            "no-undef": "error",
            "no-unused-vars": ["error", { argsIgnorePattern: "^_" }],
            "vue/no-unused-vars": ["error", { ignorePattern: "^_" }],
            "vue/require-v-for-key": "error",
            "vue/no-v-html": "error",
            "vue/no-mutating-props": "error",
            "vue/return-in-computed-property": "error",
            "vue/no-side-effects-in-computed-properties": "error",
            // Warnings for code quality (not errors)
            "vue/attributes-order": "warn",
            "vue/first-attribute-linebreak": "warn",
        },
        languageOptions: {
            globals: {
                // Define globales para el browser
                window: "readonly",
                document: "readonly",
                console: "readonly",
                $: "readonly",
                jQuery: "readonly",
                axios: "readonly",
                localStorage: "readonly",
                setTimeout: "readonly",
                setInterval: "readonly",
                clearTimeout: "readonly",
                clearInterval: "readonly",
                URL: "readonly",
                FormData: "readonly",
                File: "readonly",
                URLSearchParams: "readonly",
                __dirname: "readonly",
            },
        },
    },
];
