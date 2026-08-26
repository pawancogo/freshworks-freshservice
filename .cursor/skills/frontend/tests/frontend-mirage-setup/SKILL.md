---
name: frontend-mirage-setup
description: Extract and create/update Mirage factories and endpoints for ALL components based on what tests need; invoked by frontend-test-router at Step 3.3-3.4. Use ONLY when invoked by the Generate Frontend Tests command (via router).
---

# Frontend Mirage Setup

**Invoked by**: the **Generate Frontend Tests** command (via frontend-test-router skill at Step 3.3-3.4). Do **not** use this skill from general chat; only when the router invokes it as part of the command workflow.

**Purpose**: Extract and create/update Mirage factories and endpoints for ALL components based on what tests actually need

**Batch Processing**: This skill generates factories (Step 3.3) and endpoints (Step 3.4) for ALL components at once. The router handles confirmation after each batch.

## When to Use

Use this skill **only** when you are already executing the **Generate Frontend Tests** command and the frontend-test-router has reached Step 3.3 or 3.4:
- Test files have already been created; you need to create or update Mirage factories and/or endpoints for ALL components
- **Step 3.3**: Factory creation/update - extract data properties from what tests use
- **Step 3.4**: Endpoints creation/update - extract API calls from what tests make

Only create properties/endpoints that tests actually need. For each model: if files exist, extend them; if not, create new ones.

**Component and model list**: Use the same infrastructure paths the router determined in Step 2 (test files, factories, endpoints per component). Extract which factory properties and API endpoints are needed by reading the test files generated in Step 3.1. Process ALL components/models in one pass for Step 3.3 (factories), then again for Step 3.4 (endpoints). All paths below are relative to the repository root; Mirage files live under `frontend/mirage/`.

## Instructions

### Factory Creation

### Factory Template

```javascript
// frontend/mirage/factories/model-name.js
import { Factory, trait } from 'ember-cli-mirage';
import faker from 'faker';

export default Factory.extend({
  // Basic fields
  id(i) { return i + 1; },
  name() { return faker.lorem.words(3); },
  description() { return faker.lorem.paragraph(); },
  'created-at'() { return faker.date.past().toISOString(); },
  'updated-at'() { return faker.date.recent().toISOString(); },

  // Status/state fields
  status: 'active',
  isActive: true,

  // Traits for variations
  inactive: trait({
    status: 'inactive',
    isActive: false
  }),

  // Trait with relationship
  withRelated: trait({
    afterCreate(model, server) {
      const related = server.create('related-model');
      model.update({ relatedId: related.id });
    }
  }),

  // Trait with multiple related records
  withComments: trait({
    afterCreate(model, server) {
      // Use parentId pattern when child records have foreign key reference to parent
      // Child records are independent entities stored separately (e.g., comments, logs, attachments)
      // Example: alert-logs with alert_id, comments with parent_id, attachments with attachable_id
      server.createList('comment', 3, { parentId: model.id });
      
      // Use update with relatedModels pattern when parent model needs related data as part of its structure
      // Related models are embedded/associated in parent's data (e.g., rosters in shift, shifts in schedule)
      // Example: shift.update({ rosters: server.createList('roster', 1) })
      const relatedModels = server.createList('related-model', 3);
			model.update({
				relatedModels: relatedModels.map((relatedModel) => ({ id: relatedModel.id }))
			})
    }
  })
});
```

### Naming Conventions
- File: `frontend/mirage/factories/model-name.js` (kebab-case)
- Traits: camelCase, descriptive (`withResponder`, `inactive`, `archived`)

---

### Endpoint Creation

### Endpoint Template

```javascript
// frontend/mirage/endpoints/model-name.js
import Response from 'ember-cli-mirage/response';

const ERRORS = {
  server: { errors: [{ message: 'Internal server error', code: 'server_error' }] },
  validation: { errors: [{ field: 'name', message: "Name can't be blank", code: 'blank' }] },
  notFound: { errors: [{ message: 'Record not found', code: 'not_found' }] }
};

export default function modelNameRoutes(server) {
  // GET single
  server.get('/api/_/model-names/:id', (schema, request) => {
    if (server.internalServerError) return new Response(500, {}, ERRORS.server);
    const record = schema.modelNames.find(request.params.id);
    return record || new Response(404, {}, ERRORS.notFound);
  });

  // LIST: server.get('/api/_/model-names', ...) - return schema.modelNames.all()
  // CREATE: server.post('/api/_/model-names', ...) - check validationError, return schema.create('model-name',...)
  // UPDATE: server.put('/api/_/model-names/:id', ...) - check validationError, return record.update(...)
  // DELETE: server.delete('/api/_/model-names/:id', ...) - record.destroy(), return new Response(204)
}
```

### Register in Config

```javascript
// frontend/mirage/config.js
import modelNameRoutes from './endpoints/model-name';

export default function () {
  modelNameRoutes(this);
}
```

---

### Rules

1. **Never create new fixtures** - Only use if they already exist, but you can update the fixuture to add a new entry if needed
2. **Create endpoint files** - No inline `server.get()` in tests
3. **Use server flags** for errors - Set true, test, reset to false
4. **Use factories** - Not manual object creation
5. **Check existing first** - Extend, don't duplicate
6. **Enusre proper mock data for the test cases** Analyse the newly added cases and ensure the required data is updated in the fixtures or Factories if existing setup is reused

---

### After Completion

### Step 3.3: After Factory Generation

**Generate factories for ALL models, then the router will present a consolidated summary.**

**Do NOT ask for individual confirmation** - the router handles confirmation after all factories are generated.

After generating all factories, the router will present:
- List of all generated/updated factory files
- Summary of fields and traits added
- Confirmation prompt to proceed to endpoint generation

**Note**: Individual file confirmations are handled by the router at Step 3.3.

### Step 3.4: After Endpoint Generation

**Generate endpoints for ALL models, then the router will present a consolidated summary.**

**Do NOT ask for individual confirmation** - the router handles confirmation after all endpoints are generated.

After generating all endpoints, the router will present:
- List of all generated/updated endpoint files
- Summary of endpoints added
- Reminder to register in mirage/config.js
- Confirmation prompt to complete workflow

**Note**: Individual file confirmations are handled by the router at Step 3.4.
