import { describe, it, expect } from "vitest";

// Función de utilidad de ejemplo
const formatCurrency = (amount) => {
    return new Intl.NumberFormat("es-ES", {
        style: "currency",
        currency: "USD",
    }).format(amount);
};

const validateEmail = (email) => {
    const re = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
    return re.test(email);
};

const truncateString = (str, maxLength) => {
    if (str.length <= maxLength) return str;
    return str.substring(0, maxLength) + "...";
};

describe("Utility Functions", () => {
    describe("formatCurrency", () => {
        it("should format number to currency", () => {
            const result = formatCurrency(1234.56);
            expect(result).toContain("1");
            expect(result).toContain("234");
        });

        it("should handle zero", () => {
            const result = formatCurrency(0);
            expect(result).toBeTruthy();
        });

        it("should handle negative numbers", () => {
            const result = formatCurrency(-100);
            expect(result).toBeTruthy();
        });
    });

    describe("validateEmail", () => {
        it("should validate correct email format", () => {
            expect(validateEmail("test@example.com")).toBe(true);
            expect(validateEmail("user.name@domain.co.uk")).toBe(true);
        });

        it("should reject invalid email format", () => {
            expect(validateEmail("invalid.email")).toBe(false);
            expect(validateEmail("@example.com")).toBe(false);
            expect(validateEmail("test@")).toBe(false);
        });

        it("should reject empty string", () => {
            expect(validateEmail("")).toBe(false);
        });
    });

    describe("truncateString", () => {
        it("should truncate string exceeding maxLength", () => {
            const result = truncateString("Hello World", 5);
            expect(result).toBe("Hello...");
        });

        it("should not truncate string within maxLength", () => {
            const result = truncateString("Hello", 10);
            expect(result).toBe("Hello");
        });

        it("should handle exact length", () => {
            const result = truncateString("Hello", 5);
            expect(result).toBe("Hello");
        });

        it("should handle empty string", () => {
            const result = truncateString("", 5);
            expect(result).toBe("");
        });
    });
});
