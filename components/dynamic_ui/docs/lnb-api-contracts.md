# LNB Module Preferences - API Contracts

> **Phase 1** | `module_type` = `lnb`
>
> Internal API for managing agent-level Left Navigation Bar (LNB) customisation.
> These are private APIs (`/api/_/`) consumed by the React MFE frontend only.

---

## Table of Contents

- [Base URL](#base-url)
- [Authentication](#authentication)
- [Common Headers](#common-headers)
- [Common Error Responses](#common-error-responses)
- [Key Design Decisions](#key-design-decisions)
- [Endpoints](#endpoints)
  - [1. GET - Show Preferences](#1-get---show-preferences)
  - [2. PUT - Update Preferences](#2-put---update-preferences)
  - [3. PUT - Reset to Default](#3-put---reset-to-default)
- [Response Key Definitions](#response-key-definitions)
- [Full Default Response (All Widgets)](#full-default-response-all-widgets)
- [Sample Customized Response](#sample-customized-response)

---

## Base URL

```
/api/_/dynamic_ui/preferences
```

## Authentication

All endpoints require an authenticated agent session. Unauthenticated requests receive `401 Unauthorized`.

## Common Headers


| Header         | Value                         |
| -------------- | ----------------------------- |
| `Content-Type` | `application/json`            |
| `Accept`       | `application/json`            |
| `X-CSRF-Token` | CSRF token from page meta tag |


## Common Error Responses

### 401 Unauthorized

```json
{
  "code": "unauthenticated",
  "message": "Authentication required"
}
```

### 403 Forbidden (Feature not enabled)

```json
{
  "code": "require_feature",
  "message": "This feature is not available for your account"
}
```

### 400 Bad Request (Invalid module_type)

```json
{
  "code": "invalid_module_type",
  "message": "Invalid module type: xyz"
}
```

### 422 Unprocessable Entity (Validation errors)

```json
{
  "errors": [
    "Preferences contains unknown identifier: invalid_widget",
    "Preferences each widget must have identifier and pinned"
  ]
}
```

---

## Key Design Decisions

### 1. Asymmetric Request/Response (Standard REST Pattern)

All responses (GET, PUT response, RESET response, bootstrap) return the **same full shape** including children. The PUT **request** only sends top-level widgets because children are not agent-customizable for LNB, if sent, BE ignors it silently.

This is the same pattern as `locked` — server-enriched data that appears in responses but is not sent by the client:


| Key          | In PUT request?      | In responses? | Source                                      |
| ------------ | -------------------- | ------------- | ------------------------------------------- |
| `identifier` | Yes                  | Yes           | Agent input                                 |
| `pinned`     | Yes                  | Yes           | Agent input                                 |
| `locked`     | No                   | Yes           | Server-computed from WidgetConfig           |
| `children`   | No (LNB) - preferred | Yes           | Server-computed from WidgetConfig constants |


### 2. DB Stores Top-Level Only for LNB

```
PUT sends:   { widgets: [{ identifier: "tickets", pinned: true }, ...] }
DB stores:   exactly what FE sends (top-level only)
Response:    MergeService attaches children from WidgetConfig constants as needed
```

Children are always derived from WidgetConfig defaults because they are **not agent-customizable** for LNB. Their order is fixed, their pinned state follows the parent. BE strips any `children` key if FE accidentally sends it in the PUT for LNB.

> **Phase 2 note:** For detail layout modules (e.g., `ticket_details`), FE **will** send children in the PUT request because they are independently customizable. DB will store children for those modules. Controlled by `CHILDREN_INHERIT_PINNED` flag per module in WidgetConfig.

### 3. Children Inherit Parent's `pinned` State (LNB Only)

For LNB widgets with children (e.g., `tickets`, `dashboard`, `assets`):

- **Parent `pinned: true`** → all children `pinned: true`
- **Parent `pinned: false`** → all children `pinned: false`
- Agent cannot reorder or pin/unpin individual children

---

## Endpoints

### 1. GET - Show Preferences

Returns the fully merged, access-filtered LNB widget list for the current agent, **including children** from WidgetConfig constants.

**When to call:** After a PUT (save) or PUT reset to refresh local state. On initial page load, use `window.REACT_LNB_ATTRIBUTES` instead (same shape, zero API calls).

```
GET /api/_/dynamic_ui/preferences/:module_type
```

#### Path Parameters


| Parameter     | Type   | Required | Description                       |
| ------------- | ------ | -------- | --------------------------------- |
| `module_type` | string | Yes      | Module identifier. Phase 1: `lnb` |


#### Request

```http
GET /api/_/dynamic_ui/preferences/lnb HTTP/1.1
Accept: application/json
```

No request body.

#### Success Response

**Status:** `200 OK`

```json
{
  "widgets": [
    { "identifier": "freddy", "pinned": true, "locked": false },
    {
      "identifier": "dashboard", "pinned": true, "locked": false,
      "children": [
        { "identifier": "this_helpdesk", "pinned": true, "locked": false },
        { "identifier": "msp_dashboard", "pinned": true, "locked": false }
      ]
    },
    {
      "identifier": "tickets", "pinned": true, "locked": false,
      "children": [
        { "identifier": "ticket_list", "pinned": true, "locked": false },
        { "identifier": "ticket_kanban", "pinned": true, "locked": false }
      ]
    },
    { "identifier": "problems", "pinned": false, "locked": false },
    { "identifier": "settings", "pinned": true, "locked": true }
  ]
}
```

> **Note:** The `widgets` array only contains widgets the agent has access to — inaccessible widgets are excluded entirely. Children are derived from WidgetConfig constants and inherit `pinned` from parent.

---

### 2. PUT - Update Preferences

Saves the agent's customized widget ordering and pinned state. **Only top-level widgets** are sent in the request body (no children). On success, responds with the full merged response **including children** (same shape as GET).

**When to call:** When agent clicks "Save" in the LNB edit modal.

```
PUT /api/_/dynamic_ui/preferences/:module_type
```

#### Path Parameters


| Parameter     | Type   | Required | Description                       |
| ------------- | ------ | -------- | --------------------------------- |
| `module_type` | string | Yes      | Module identifier. Phase 1: `lnb` |


#### Request Body

Array order defines the display order. **Top-level widgets only.** No children, no `position` key, if provided by FE, it will be removed in BE by default.

```json
{
  "widgets": [
    { "identifier": "freddy", "pinned": true, "locked": false },
    { "identifier": "dashboard", "pinned": true, "locked": false },
    {
      "identifier": "tickets", "pinned": true, "locked": false,
      "children": [
        { "identifier": "ticket_list", "pinned": true, "locked": false },
        { "identifier": "ticket_kanban", "pinned": true, "locked": false }
      ]
    },
    { "identifier": "problems", "pinned": false, "locked": false },
    { "identifier": "settings", "pinned": true, "locked": true }
  ]
}
```

**Request body rules:**


| Rule            | Description                                                                                                                                    |
| --------------- | ---------------------------------------------------------------------------------------------------------------------------------------------- |
| `identifier`    | Required. Must be a valid top-level identifier from WidgetConfig                                                                               |
| `pinned`        | Required. `true` = show in LNB, `false` = show in More menu                                                                                    |
| Array order     | Defines display order. First item = top of LNB                                                                                                 |
| No `children`   | Children are not sent for LNB. BE ignores/strips any `children` sent for LNB. For Phase 2 modules, children will be sent and not removed in BE |
| `locked` items  | FE should include `locked` widgets (e.g., `settings`) in the array. BE preserves the data                                                      |
| Missing widgets | If agent doesn't have access to a widget, it can be omitted. MergeService will re-insert it if access is granted later                         |


#### Success Response

**Status:** `200 OK`

Full merged response with children — **same shape as GET**. FE can immediately re-render the full LNB with submenus without page reload.

```json
{
  "widgets": [
    {
      "identifier": "tickets", "pinned": true, "locked": false,
      "children": [
        { "identifier": "ticket_list", "pinned": true, "locked": false },
        { "identifier": "ticket_kanban", "pinned": true, "locked": false }
      ]
    },
    {
      "identifier": "dashboard", "pinned": true, "locked": false,
      "children": [
        { "identifier": "this_helpdesk", "pinned": true, "locked": false },
        { "identifier": "msp_dashboard", "pinned": true, "locked": false }
      ]
    },
    { "identifier": "freddy", "pinned": false, "locked": false },
    { "identifier": "problems", "pinned": true, "locked": false },
    { "identifier": "changes", "pinned": true, "locked": false },
    { "identifier": "releases", "pinned": false, "locked": false },
    { "identifier": "tasks", "pinned": true, "locked": false },
    { "identifier": "timesheets", "pinned": false, "locked": false },
    {
      "identifier": "services", "pinned": true, "locked": false,
      "children": [
        { "identifier": "service_list", "pinned": true, "locked": false },
        { "identifier": "alerts", "pinned": true, "locked": false }
      ]
    },
    {
      "identifier": "assets", "pinned": true, "locked": false,
      "children": [
        { "identifier": "inventory", "pinned": true, "locked": false },
        { "identifier": "cloud_assets", "pinned": true, "locked": false },
        { "identifier": "software", "pinned": true, "locked": false },
        { "identifier": "contracts", "pinned": true, "locked": false },
        { "identifier": "purchase_orders", "pinned": true, "locked": false }
      ]
    },
    { "identifier": "projects", "pinned": true, "locked": false },
    { "identifier": "workload", "pinned": false, "locked": false },
    { "identifier": "solutions", "pinned": true, "locked": false },
    {
      "identifier": "reports", "pinned": true, "locked": false,
      "children": [
        { "identifier": "new_analytics", "pinned": true, "locked": false },
        { "identifier": "standard_reports", "pinned": true, "locked": false },
        { "identifier": "fr_projects_analytics", "pinned": true, "locked": false },
        { "identifier": "post_incident_report", "pinned": true, "locked": false }
      ]
    },
    {
      "identifier": "employees", "pinned": true, "locked": false,
      "children": [
        { "identifier": "onboarding_requests", "pinned": true, "locked": false },
        { "identifier": "offboarding_requests", "pinned": true, "locked": false },
        { "identifier": "journey_requests", "pinned": true, "locked": false }
      ]
    },
    { "identifier": "clients", "pinned": false, "locked": false },
    { "identifier": "settings", "pinned": true, "locked": true }
  ]
}
```

#### Error Response

**Status:** `422 Unprocessable Entity`

```json
{
  "errors": [
    "Preferences contains unknown identifier: invalid_widget"
  ]
}
```

---

### 3. DELETE - Reset to Default

Deletes the agent's saved preferences and returns the default widget list with children. All widgets in system default order, all `pinned: true`.

**When to call:** When agent clicks "Reset to default" in the LNB edit modal.

```
DELETE /api/_/dynamic_ui/preferences/:module_type
```

#### Path Parameters


| Parameter     | Type   | Required | Description                       |
| ------------- | ------ | -------- | --------------------------------- |
| `module_type` | string | Yes      | Module identifier. Phase 1: `lnb` |


#### Request

```http
DELETE /api/_/dynamic_ui/preferences/lnb HTTP/1.1
```

No request body.

#### Success Response

**Status:** `200 OK`

Returns the default widget list with children (same shape as GET). All widgets in system default order, all `pinned: true`.

See [Full Default Response (All Widgets)](#full-default-response-all-widgets) for the complete response body.

#### BE Behavior

1. Delete the `agent_configs` row for this agent + config_id (URL still uses :module_type) + global workspace_id
2. Bust Memcache (`after_destroy` callback)
3. Run MergeService with `saved_prefs: nil` → produces default output with children
4. Return the full response

---

## Response Key Definitions

All responses (GET, PUT response, RESET response, bootstrap) share the **same shape**:


| Key           | Type    | Description                                                                                                                                                     |
| ------------- | ------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `module_type` | string  | The module type identifier (`lnb`)                                                                                                                              |
| `widgets`     | array   | Ordered array of widget objects. Array order = display order                                                                                                    |
| `identifier`  | string  | Unique widget identifier (e.g., `tickets`, `dashboard`)                                                                                                         |
| `pinned`      | boolean | `true` = render in LNB, `false` = render in "More" overflow menu. Children inherit from parent                                                                  |
| `locked`      | boolean | `true` = widget is fixed position, cannot be reordered or unpinned. Derived from WidgetConfig                                                                   |
| `children`    | array   | Ordered array of child widgets (same shape: `identifier`, `pinned`, `locked`). Derived from WidgetConfig constants. Only present on widgets that have sub-items |


**Key distinctions:**

- `locked` and `children` are **never stored in DB** — computed by MergeService on every read from WidgetConfig constants
- PUT request body only has `identifier` + `pinned` per widget. No `locked`, no `children`
- Children's `pinned` is inherited from parent (LNB). Phase 2 modules will have independent `pinned` per child

---

## Full Default Response (All Widgets)

This is the response when an agent has **no saved customisation** (first-time user or after reset). All widgets in system default order, all `pinned: true`. Only widgets the agent has access to are included.

The example below shows a **fully privileged agent on an Enterprise account** with all features enabled:

```json
{
  "widgets": [
    { "identifier": "freddy", "pinned": true, "locked": false },
    {
      "identifier": "dashboard", "pinned": true, "locked": false,
      "children": [
        { "identifier": "this_helpdesk", "pinned": true, "locked": false },
        { "identifier": "msp_dashboard", "pinned": true, "locked": false }
      ]
    },
    { "identifier": "clients", "pinned": true, "locked": false },
    {
      "identifier": "tickets", "pinned": true, "locked": false,
      "children": [
        { "identifier": "ticket_list", "pinned": true, "locked": false },
        { "identifier": "ticket_kanban", "pinned": true, "locked": false }
      ]
    },
    {
      "identifier": "employees", "pinned": true, "locked": false,
      "children": [
        { "identifier": "onboarding_requests", "pinned": true, "locked": false },
        { "identifier": "offboarding_requests", "pinned": true, "locked": false },
        { "identifier": "journey_requests", "pinned": true, "locked": false }
      ]
    },
    { "identifier": "problems", "pinned": true, "locked": false },
    { "identifier": "changes", "pinned": true, "locked": false },
    { "identifier": "releases", "pinned": true, "locked": false },
    { "identifier": "tasks", "pinned": true, "locked": false },
    { "identifier": "timesheets", "pinned": true, "locked": false },
    {
      "identifier": "services", "pinned": true, "locked": false,
      "children": [
        { "identifier": "service_list", "pinned": true, "locked": false },
        { "identifier": "alerts", "pinned": true, "locked": false }
      ]
    },
    {
      "identifier": "assets", "pinned": true, "locked": false,
      "children": [
        { "identifier": "inventory", "pinned": true, "locked": false },
        { "identifier": "cloud_assets", "pinned": true, "locked": false },
        { "identifier": "software", "pinned": true, "locked": false },
        { "identifier": "contracts", "pinned": true, "locked": false },
        { "identifier": "purchase_orders", "pinned": true, "locked": false }
      ]
    },
    { "identifier": "projects", "pinned": true, "locked": false },
    { "identifier": "workload", "pinned": true, "locked": false },
    { "identifier": "solutions", "pinned": true, "locked": false },
    {
      "identifier": "reports", "pinned": true, "locked": false,
      "children": [
        { "identifier": "new_analytics", "pinned": true, "locked": false },
        { "identifier": "standard_reports", "pinned": true, "locked": false },
        { "identifier": "fr_projects_analytics", "pinned": true, "locked": false },
        { "identifier": "post_incident_report", "pinned": true, "locked": false }
      ]
    },
    { "identifier": "settings", "pinned": true, "locked": true }
  ]
}
```

**Widget count:** 17 top-level widgets, 18 children (35 total)

**Default order (top to bottom):**


| #   | Identifier   | Locked  | Children                                                                             |
| --- | ------------ | ------- | ------------------------------------------------------------------------------------ |
| 1   | `freddy`     | No      | --                                                                                   |
| 2   | `dashboard`  | No      | `this_helpdesk`, `msp_dashboard`                                                     |
| 3   | `clients`    | No      | --                                                                                   |
| 4   | `tickets`    | No      | `ticket_list`, `ticket_kanban`                                                       |
| 5   | `employees`  | No      | `onboarding_requests`, `offboarding_requests`, `journey_requests`                    |
| 6   | `problems`   | No      | --                                                                                   |
| 7   | `changes`    | No      | --                                                                                   |
| 8   | `releases`   | No      | --                                                                                   |
| 9   | `tasks`      | No      | --                                                                                   |
| 10  | `timesheets` | No      | --                                                                                   |
| 11  | `services`   | No      | `service_list`, `alerts`                                                             |
| 12  | `assets`     | No      | `inventory`, `cloud_assets`, `software`, `contracts`, `purchase_orders`              |
| 13  | `projects`   | No      | --                                                                                   |
| 14  | `workload`   | No      | --                                                                                   |
| 15  | `solutions`  | No      | --                                                                                   |
| 16  | `reports`    | No      | `new_analytics`, `standard_reports`, `fr_projects_analytics`, `post_incident_report` |
| 17  | `settings`   | **Yes** | --                                                                                   |


> **Note:** An agent without all privileges will see a subset. For example, an agent without `view_problems` privilege will not see `problems` in the response at all.

---

## Sample Customized Response

An agent who has reordered their LNB: moved `tickets` to top, moved several modules to "More" menu, and doesn't have access to `workload` (filtered out by BE). Note how children of `pinned: false` parents inherit `pinned: false`:

```json
{
  "widgets": [
    {
      "identifier": "tickets", "pinned": true, "locked": false,
      "children": [
        { "identifier": "ticket_list", "pinned": true, "locked": false },
        { "identifier": "ticket_kanban", "pinned": true, "locked": false }
      ]
    },
    {
      "identifier": "dashboard", "pinned": true, "locked": false,
      "children": [
        { "identifier": "this_helpdesk", "pinned": true, "locked": false }
      ]
    },
    { "identifier": "freddy", "pinned": true, "locked": false },
    { "identifier": "changes", "pinned": true, "locked": false },
    { "identifier": "tasks", "pinned": true, "locked": false },
    {
      "identifier": "assets", "pinned": true, "locked": false,
      "children": [
        { "identifier": "inventory", "pinned": true, "locked": false },
        { "identifier": "software", "pinned": true, "locked": false },
        { "identifier": "contracts", "pinned": true, "locked": false }
      ]
    },
    { "identifier": "solutions", "pinned": true, "locked": false },
    {
      "identifier": "reports", "pinned": true, "locked": false,
      "children": [
        { "identifier": "new_analytics", "pinned": true, "locked": false },
        { "identifier": "standard_reports", "pinned": true, "locked": false }
      ]
    },
    { "identifier": "problems", "pinned": false, "locked": false },
    { "identifier": "releases", "pinned": false, "locked": false },
    { "identifier": "timesheets", "pinned": false, "locked": false },
    {
      "identifier": "services", "pinned": false, "locked": false,
      "children": [
        { "identifier": "service_list", "pinned": false, "locked": false },
        { "identifier": "alerts", "pinned": false, "locked": false }
      ]
    },
    { "identifier": "clients", "pinned": false, "locked": false },
    { "identifier": "settings", "pinned": true, "locked": true }
  ]
}
```

**What's different from default:**


| Change                                                                             | Description                                                                   |
| ---------------------------------------------------------------------------------- | ----------------------------------------------------------------------------- |
| `tickets` moved to position 1                                                      | Agent prioritizes ticket management                                           |
| `problems`, `releases`, `timesheets`, `services`, `clients` set to `pinned: false` | Moved to "More" overflow menu                                                 |
| `services.children` all `pinned: false`                                            | Children inherit parent's unpinned state                                      |
| `msp_dashboard` absent from `dashboard.children`                                   | Agent doesn't have MSP access (filtered by BE)                                |
| `employees` absent entirely                                                        | Agent doesn't have onboarding/offboarding/journey privileges (filtered by BE) |
| `workload` absent entirely                                                         | Agent doesn't have workload management privilege (filtered by BE)             |
| `projects` absent entirely                                                         | Agent doesn't have project access (filtered by BE)                            |


---

