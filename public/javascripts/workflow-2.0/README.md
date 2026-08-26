# Workflow 2.0 - Feature-Based Architecture

## Problem with Legacy Architecture

The original `workflow/` system followed a **monolithic structure** with tightly coupled logic and no modular boundaries. As the codebase grew, this design led to significant issues:

- **High Interdependencies**: Changes in one part often broke or impacted others.
- **Limited Scalability**: Adding new features required manual wiring into centralized logic, increasing risk and duplication.
- **Poor Maintainability**: Debugging and refactoring became harder as complexity grew.
- **Duplicate Logic**: Similar operations were re-implemented across modules.
- **Low Clarity**: Difficult for new developers to understand system boundaries or ownership.

## Overview

Workflow 2.0 implements a **feature-based architecture** that provides modern, modular JavaScript code while maintaining full compatibility with the existing legacy workflow system. Each feature is self-contained with its own logic, while templates and utilities are grouped into shared common folders.

## Architecture Principles

### 1. Feature-Based Organization
- Each workflow feature (e.g., `subflow`, `loop`) is organized as a complete feature.
- Features contain their own logic.
- Templates and utilities are grouped into shared common folders.
- Clear separation of concerns with dedicated directories.

### 2. ES6 Compatibility with Uglifier
- Uses ES6 features supported by Uglifier with `harmony: true`.
- Avoids ES2020+ features (async/await, optional chaining, nullish coalescing, object spread, class fields, private fields).
- Maintains compatibility with legacy asset pipeline.

### 3. Gradual Migration Strategy
- New features built in `workflow-2.0/` directory.
- Legacy code in `workflow/` remains unchanged.
- Seamless integration through shared global objects.

## Directory Structure

```bash
workflow-2.0/
├── constants/                 # Shared constants organized by context
│   ├── grid.js               # Grid layout and positioning constants
│   ├── [feature].js          # Feature-specific constants
│   ├── workflow.js           # General workflow constants
│   └── index.js              # Main entry point for all constants
├── utils/                    # Shared utility functions
│   ├── [feature].js          # Feature-specific utilities
│   ├── node.js               # Node-related utilities
│   └── index.js              # Main entry point for all utilities
├── core/                     # Core functional components
│   ├── [component].js        # Core component logic
│   └── index.js              # Main entry point for core components
├── features/                 # Feature implementations
│   └── [feature-name]/       # Individual feature directory
│       ├── cdn.js            # CDN entry point for feature assets
│       └── index.js          # Feature initialization and lifecycle management
├── templates/                # UI templates organized by feature
│   └── [feature-name]/
└── cdn.js                    # Main CDN entry point
```

### Core Directory

The `core/` directory contains essential functional components that are shared across multiple features. These components provide foundational logic and services that support the entire workflow system, ensuring consistency and reducing duplication. By centralizing core functionalities, the architecture promotes reusability and simplifies maintenance.

## Benefits

- **Improved Team Collaboration**: Feature ownership by teams and parallel development on different features enhance productivity.
- **Faster Development Cycles**: Independent feature development reduces dependencies and speeds up release times.
- **Reduced Maintenance Costs**: Modular design simplifies debugging and refactoring, lowering long-term maintenance efforts.

## Migration Timeline

- **Phase 1**: Feature extraction and initial setup (Completed)
- **Phase 2**: Feature expansion and integration (Ongoing)
- **Phase 3**: Legacy modernization and full migration (Planned)

## Integration Patterns

For detailed integration patterns and implementation specifics, please refer to the README files within each feature directory, such as `features/subflow/README.md`.