import { describe, it, expect, beforeEach } from "vitest";

/**
 * API Service Mock/Example
 */
class ApiService {
    constructor(baseURL = "http://localhost:8000/api") {
        this.baseURL = baseURL;
    }

    async get(_endpoint) {
        // Simulación de GET request
        return new Promise((resolve) => {
            resolve({ status: 200, data: { message: "Success" } });
        });
    }

    async post(endpoint, data) {
        // Simulación de POST request
        return new Promise((resolve) => {
            resolve({ status: 201, data: { id: 1, ...data } });
        });
    }

    getUrl(endpoint) {
        return `${this.baseURL}${endpoint}`;
    }

    isValidEndpoint(endpoint) {
        return endpoint.startsWith("/");
    }
}

describe("ApiService", () => {
    let apiService;

    beforeEach(() => {
        apiService = new ApiService("http://localhost:8000/api");
    });

    it("should instantiate with correct baseURL", () => {
        expect(apiService.baseURL).toBe("http://localhost:8000/api");
    });

    it("should build correct URL", () => {
        const url = apiService.getUrl("/users");
        expect(url).toBe("http://localhost:8000/api/users");
    });

    it("should validate endpoint format", () => {
        expect(apiService.isValidEndpoint("/users")).toBe(true);
        expect(apiService.isValidEndpoint("users")).toBe(false);
    });

    it("should handle GET requests", async () => {
        const response = await apiService.get("/users");
        expect(response.status).toBe(200);
        expect(response.data).toBeDefined();
    });

    it("should handle POST requests", async () => {
        const data = { name: "John", email: "john@example.com" };
        const response = await apiService.post("/users", data);
        expect(response.status).toBe(201);
        expect(response.data.name).toBe("John");
    });

    it("should use custom baseURL", () => {
        const customService = new ApiService("https://api.example.com/v1");
        expect(customService.baseURL).toBe("https://api.example.com/v1");
    });
});
