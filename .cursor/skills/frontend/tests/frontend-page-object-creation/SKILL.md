---
name: frontend-page-object-creation
description: Extract and create/extend page objects for ALL components based on what tests use; invoked by frontend-test-router at Step 3.2. Use ONLY when invoked by the Generate Frontend Tests command (via router).
---

# Frontend Page Object Creation

**Invoked by**: the **Generate Frontend Tests** command (via frontend-test-router skill at Step 3.2). Do **not** use this skill from general chat; only when the router invokes it as part of the command workflow.

**Purpose**: Extract and create/extend page objects for ALL components based on what tests actually use

**Batch Processing**: This skill generates page objects for ALL components at once. The router handles confirmation after all files are generated.

## When to Use

Use this skill **only** when you are already executing the **Generate Frontend Tests** command and the frontend-test-router has reached Step 3.2:
- Test files have already been created; you need to extract or create page objects for ALL components
- You are creating/updating page object infrastructure: extract selectors from what test files use, add `data-test-id` to templates if needed, and only create selectors that tests reference (e.g., `Page.title`, `Page.button.click()`)

**For each component**: If page object exists, extend it with new selectors; if not, create a new file mirroring the component path.

**Component list**: Use the same list of components the router presented at Step 1 and Step 2 (from `.cursor/skills/frontend/tests/.temp/test-cases-mapping.md`). Process ALL of those components in one pass.

## Instructions

### Location & Naming

| Item | Convention |
|------|------------|
| Path | `frontend/tests/pages/components/[component-path].js` |
| Export | Single `create()` result |
| Properties | camelCase, descriptive |
| Selectors | `data-test-id` preferred |

Selector naming: `[component]-[element]-[purpose]` (e.g., `ticket-list-table`, `modal-submit-button`)

---

### Page Object Template

```javascript
// frontend/tests/pages/components/[component-path].js
import { clickable, fillable, create, isVisible, hasClass, text, collection, attribute, value, property } from 'ember-cli-page-object';

const SELECTORS = {
  root: '[data-test-id=component-name]',
  title: '[data-test-id=component-title]',
  actionButton: '[data-test-id=action-button]',
  listItem: '[data-test-id=list-item]'
};

export default create({
  scope: SELECTORS.root,
  
  // Simple property - when scope is set, don't pass scope selector again
  isVisible: isVisible(),
  title: text(SELECTORS.title), // Child selector passed as argument
  
  // Nested object
  actionButton: {
    scope: SELECTORS.actionButton,
    // When scope is set, properties targeting the scope element don't pass selector
    isVisible: isVisible(),
    isDisabled: attribute('disabled'), // No selector argument when scope is set
    click: clickable() // No selector argument when scope is set
  },
  
  // Collection
  items: collection(SELECTORS.listItem, {
    text: text(),
    click: clickable(),
    isSelected: hasClass('selected')
  })
});
```

---

### Common Pattern Snippets

### Forms

**⚠️ IMPORTANT**: 
- **Form fields with `data-test-field-name`** (from `<FormFor>`/`<DynamicFormFor>`): Use `FormFields` utility
- **Simple inputs with `data-test-id`**: Use page object properties

```javascript
// For simple inputs (data-test-id), not form fields
nameInput: {
  fill: fillable('[data-test-id=name-input]'),
  value: value('[data-test-id=name-input]'),
  hasError: isVisible('[data-test-id=name-input-error]')
},
submit: clickable('[data-test-id=submit-button]')
```

### Tables
```javascript
table: {
  scope: 'table',
  // When scope is set, don't pass scope selector to isVisible()
  isVisible: isVisible(),
  // Child selectors are passed as arguments
  isEmpty: isVisible('[data-test-id=empty-state]'),
  
  headers: collection('th', { // Relative to scope
    text: text(),
    click: clickable()
  }),
  
  rows: collection('tbody tr', { // Relative to scope
    name: text('.name-cell'),
    status: text('.status-cell'),
    clickRow: clickable(),
    inlineActions: {
      edit: clickable('[data-test-id=edit-action]'),
      delete: clickable('[data-test-id=delete-action]')
    },
    checkboxCell: {
      scope: '.checkbox-cell input',
      isChecked: property('checked'),
      click: clickable(),
    },
  })
}
bulkActions: {
  restoreBtn :'[data-test-id="delete-restore-btn"]',
  deleteForeverBtn :'[data-test-id="delete-forever-btn"]',
}
```

### Modals
```javascript
modal: {
  scope: '.ember-modal-wrapper',
  // When scope is set, don't pass scope selector to isVisible()
  isVisible: isVisible(),
  
  // Child selectors are passed as arguments
  title: text('.ember-modal-header'),
  body: text('[data-test-id=ui-modal-body]'),
  
  close: clickable('[data-test-id=ember-modal-close]'),
  confirm: clickable('.ember-modal-footer .btn-primary'),
  cancel: clickable('[data-test-id=modal-cancel]')
}
```
---

### FormFields Utility

**Location**: `tests/pages/components/utils/form-fields.js`

**Use for form fields rendered by `<FormFor>` or `<DynamicFormFor>`** (which automatically add `data-test-field-name`):

| Method | Example |
|--------|---------|
| `selectSingle(fieldName, optionIndex, scope?)` | `await FormFields.selectSingle('status', 2)` |
| `selectSingleByText(fieldName, optionText, scope?)` | `await FormFields.selectSingleByText('status', 'Open')` |
| `autocompleteSelectMultiple(fieldName, searchTerm, optionToSelect, scope?)` | `await FormFields.autocompleteSelectMultiple('agent', 'John', 0)` |
| `calendarSelectSingleDate(fieldName, date, scope?)` | `await FormFields.calendarSelectSingleDate('dueDate', this.moment.moment(new Date()).format("YYYY-MM-DD")) //never use static date here` |
| `clickCheckbox(fieldName, optionText?)` | `await FormFields.clickCheckbox('notify', 'Email')` |
| `getTextBoxValue(fieldName)` | `FormFields.getTextBoxValue('title')` |

**Usage**:
```javascript
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';

// In page object
selectStatus: async (statusIndex) => await FormFields.selectSingle('status', statusIndex, '[data-test-id=form]')

// Or directly in tests
await FormFields.selectSingle('status', 2);
```

---

### Rules

1. **Use page objects exclusively** - No `assert.dom()` in tests
2. **Define selectors as constants** - Never inline selector strings
3. **Prefer `data-test-id`** - Add to component template if needed
4. **Use FormFields for form fields** - Fields from `<FormFor>`/`<DynamicFormFor>`
5. **Keep properties stable** - Don't rename existing when extending
6. **Check shared utils first** - Always check `tests/pages/components/utils` before creating custom helpers
7. **Create specific page objects for nested components** - When testing complex nested components (custom fields, form sections, repeated items), create dedicated page objects rather than deeply nesting in parent page object. Example: `CustomAttachmentInfo.fileFields` for attachment fields instead of `CatalogDetail.attachmentFields`
8. **Scope-aware properties** - **CRITICAL**: When `scope` is set, NEVER pass the scope selector as an argument - this creates nested selectors (e.g., `'[data-test-id="x"] [data-test-id="x"]'`) which fail.
   - **Targeting scope element**: Call functions without arguments - `isVisible()`, `text()`, `clickable()`, etc.
   - **Targeting child elements**: Pass relative selectors only - `text('span')`, `clickable('[data-test-id=child]')`
   - **CRITICAL**: ALL child properties must use relative selectors (no absolute paths) when scope is set
   - **Examples:**
     ```javascript
     // ❌ WRONG - Creates nested selector
     scope: SELECTORS.ROOT, // '[data-test-id="hint"]'
     isVisible: isVisible(SELECTORS.ROOT), // '[data-test-id="hint"] [data-test-id="hint"]'
     hintText: text('[data-test-id="hint"] span'), // Absolute path
     
     // ✅ RIGHT - Relative selectors
     scope: SELECTORS.ROOT, // '[data-test-id="hint"]'
     isVisible: isVisible(), // Uses scope directly
     hintText: text('span'), // Relative to scope
     remainingCount: text('.remaining'), // Relative to scope
     ```
9. **Multiple elements matching** - **CRITICAL**: When a selector matches multiple elements, ALL single-element functions fail (`isVisible()`, `text()`, `clickable()`, `fillable()`, `attribute()`, `value()`, `hasClass()`, `property()`, `contains()`, `triggerable()`, `blurrable()`, etc.) with error: "matched more than one element. If you want to select many elements, use collections instead."
   - **Solutions:**
     - Use **collection** for iterable elements
     - Use **more specific selector** (`:first-child`, specific classes, etc.) for single element
10. **If any new element is added in hbs** - Always create new page object selectors for that, the existing page object won't have the required selector.

---

### After Completion

**Generate page objects for ALL components, then the router will present a consolidated summary.**

**Do NOT ask for individual confirmation** - the router handles confirmation after all files are generated.

After generating all page objects, the router will present:
- List of all generated/updated page object files
- Summary of properties added
- Confirmation prompt to proceed to Mirage factory generation

**Note**: Individual file confirmations are handled by the router at Step 3.2.
