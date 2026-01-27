# Visualización del Proyecto y Pipeline CI/CD

Este documento proporciona una representación visual de la arquitectura del proyecto, el flujo de trabajo de Git y la implementación del pipeline de Integración y Despliegue Continuo (CI/CD).

## Diagrama de Flujo CI/CD y Git Workflow

```mermaid
%%{init: {'theme': 'base', 'themeVariables': { 'primaryColor': '#e3f2fd', 'edgeLabelBackground':'#ffffff', 'tertiaryColor': '#f5f5f5'}}}%%
graph TD
    subgraph "1. Git Workflow (Branches)"
        feat[feature/*] -- "Pull Request" --> dev[develop]
        dev -- "Merge" --> stag[staging]
        stag -- "Merge" --> main[main]
    end

    subgraph "2. Continuous Integration (CI)"
        direction TB
        trigger{{"Push / PR Trigger"}}
        
        subgraph "Backend Quality Gates (Laravel)"
            lint_b["Laravel Pint (Linting)"]
            stan_b["PHPStan (Static Analysis)"]
            test_b["PHPUnit (Tests + Coverage)"]
        end

        subgraph "Frontend Quality Gates (Vue 3)"
            lint_f["ESLint (Linting)"]
            test_f["Vitest (Unit Tests)"]
            build_f["Vite Build (Verification)"]
        end

        trigger --> lint_b & stan_b & test_b
        trigger --> lint_f & test_f & build_f
    end

    subgraph "3. Continuous Deployment (CD)"
        direction TB
        ci_pass{"¿CI Passed?"}
        
        subgraph "Self-Hosted Runner (192.168.1.5)"
            build_art["Build & Artifact Generation<br/>(tar.gz)"]
            orchestrator["Deployment Orchestrator"]
        end
        
        deploy_stag["Deploy to Staging Server<br/>(192.168.1.6)"]
        deploy_prod["Deploy to Production Server<br/>(192.168.1.7)"]

        ci_pass -- "Yes (staging branch)" --> build_art --> orchestrator
        ci_pass -- "Yes (main branch)" --> build_art --> orchestrator
        
        orchestrator -- "SSH/SCP" --> deploy_stag
        orchestrator -- "SSH/SCP" --> deploy_prod
    end

    %% Relaciones entre secciones
    feat -.-> trigger
    dev -.-> trigger
    stag -.-> trigger
    main -.-> trigger
    
    lint_b & stan_b & test_b & lint_f & test_f & build_f --> ci_pass
```

## Descripción de los Componentes

### 1. Git Workflow
El proyecto sigue una estructura de ramas organizada:
- **`feature/*`**: Ramas para el desarrollo de nuevas funcionalidades.
- **`develop`**: Rama de integración para desarrollo.
- **`staging`**: Rama para pruebas en un entorno pre-producción.
- **`main`**: Rama estable que representa el código en producción.

### 2. Integración Continua (CI)
Cada vez que se realiza un `push` o se abre un `Pull Request`, se activan los "Quality Gates":
- **Backend**: Se verifica el formato del código, se realiza análisis estático y se ejecutan pruebas unitarias/funcionales con una base de datos PostgreSQL real.
- **Frontend**: Se verifica la calidad del código con ESLint, se ejecutan pruebas con Vitest y se valida que el proceso de `build` sea exitoso.

### 3. Despliegue Continuo (CD)
Una vez que todas las pruebas de CI pasan:
- Se genera un **artefacto de despliegue** optimizado (sin dependencias de desarrollo).
- **Staging**: Se despliega automáticamente al servidor de pruebas cuando hay cambios en la rama `staging`.
- **Production**: Se despliega automáticamente al servidor de producción cuando hay cambios en la rama `main`.
- El despliegue utiliza **GitHub Actions Self-hosted Runners** para ejecutar comandos remotos vía SSH, realizar migraciones de base de datos y optimizar la caché de Laravel.
