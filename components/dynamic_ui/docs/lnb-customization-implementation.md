# LNB Customisation - Implementation Plan & Current State

## Architecture: Hybrid Approach

### Core Principle

**BE is the source of truth for "WHAT to show"** -- ordering, merge logic, new widget insertion, privilege/feature filtering. Inaccessible widgets are removed from the response entirely.

**FE is the source of truth for "HOW to show it"** -- label copy, icons, routes, nesting/grouping UI, rendering.

**BE assigns stable widget identifiers for UX variants** -- e.g. `employees` vs `journeys`, `solutions_v1` vs `kbase` vs `kbase_insights`, `assets` vs `d42_assets`. The API still does not ship human-readable labels; identifiers are explicit so the FE can map to the correct strings and icons without guessing from filtered child lists alone.

### Design Principles

- **Single merge logic in BE** -- MergeService handles ordering, new widget insertion, removed widget cleanup, and privilege/feature filtering for all modules
- **Filter, don't flag** -- Inaccessible widgets are removed from the API response entirely. If it's in the response, the agent can use it
- **FE uses `pinned` only** -- `pinned: true` = render in LNB, `pinned: false` = render in "More" menu
- **Full response in page, zero initial API calls** -- The complete MergeService response (same as GET API) is embedded as a window attribute in the ERB page. FE renders immediately. GET API only needed after save/delete
- **Precomputed static lookups** -- `index_by` on WidgetConfig computed once at class load, not per request
- **Memoized per-request** -- Helper method caches the result for the request lifecycle
- **No label/icon/route strings in BE** -- WidgetConfig carries identifiers (including variant-specific ones), default order, locked flag, privilege/feature check lambdas
- **No privilege logic in FE** -- FE never replicates `any_workspace_privilege?` or feature checks
- **No TTL on Memcache** -- Raw prefs are pure ordering/visibility data. MergeService evaluates privilege/feature checks against live objects on every request
- **Phase 2 scales by adding WidgetConfig constants** -- Same MergeService, same API, same controller

### High-Level Architecture

```mermaid
graph LR
    subgraph BE ["BE: Source of truth for WHAT to show"]
        DB["agent_configs\n1 JSON row per agent per config_id\n(+ workspace_id)"]
        WC["WidgetConfig + LnbConstants\nidentifiers + default_order\n+ locked + privilege lambdas\n+ PRECOMPUTED LOOKUPS"]
        MS["MergeService\n1. Merge saved prefs with defaults\n2. Append non-forced gaps; insert forced gaps at position\n3. Filter out inaccessible widgets\n4. Partition pinned before unpinned"]
        CACHE["Memcache\nraw prefs per agent\nno TTL, bust on save/delete\nJSON normalized on read"]
        HELPER["LnbHelper\nbootstrap_lnb_preferences\nmemoized full MergeService response"]
        DB --> CACHE
        CACHE --> MS
        WC --> MS
        MS --> HELPER
    end

    subgraph FE ["FE: Source of truth for HOW to show"]
        FC["Render Constants\nidentifier -> label, icon,\nroute, children"]
        EN["enrichWithRenderConfig\nmap identifiers to labels/icons"]
        RN["Render\nLNB + Detail Layouts\n+ Edit Modal"]
        FC --> EN
        EN --> RN
    end

    HELPER -->|"window.REACT_LNB_ATTRIBUTES\nfull response on page load\nzero API calls"| EN
    MS -->|"GET API\nonly after save/delete"| EN
    RN -->|"PUT API:\nordered identifiers\n+ pinned + children"| DB
```



### Responsibility Split


| Concern                                    | Owner  | Details                                                          |
| ------------------------------------------ | ------ | ---------------------------------------------------------------- |
| Widget identifiers (incl. UX variants)     | **BE** | `LnbConstants` / MergeService output                             |
| Label copy, icons, routes                  | **FE** | React MFE render constants                                       |
| Default order and locked flag              | **BE** | LnbConstants code constants (precomputed lookups)                |
| Privilege/feature checks                   | **BE** | LnbPrivilege + LnbConstants lambda wiring + MergeService filter  |
| Merge: saved prefs + defaults              | **BE** | MergeService                                                     |
| Gap insertion (new deploy or access grant) | **BE** | MergeService: append gaps; optional `force_position` + `position` on a widget config |
| Removed widget cleanup                     | **BE** | MergeService                                                     |
| Pinned/unpinned ordering                   | **BE** | MergeService partition (all pinned first, then unpinned)         |
| Children pinned inheritance (LNB mode)     | **BE** | MergeService children_inherit_pinned                             |
| Persistence                                | **BE** | `agent_configs` table                                 |
| Caching                                    | **BE** | Memcache with `fetch_cas`, no TTL, bust on save/delete only      |
| First-paint data                           | **BE** | Full MergeService response in window attribute (not lightweight) |
| PUT validation                             | **BE** | Identifier Set + JSON structure check                            |
| Rendering                                  | **FE** | Map BE response onto render constants                            |
| pinned/hidden toggle                       | **FE** | `pinned: true` = LNB, `pinned: false` = More menu                |


---

## BE Implementation (Current State)

### Database: `agent_configs`

**File:** `components/dynamic_ui/db/migrate/20260406603131_create_agent_configs.rb`

One row per agent per `config_id` (and `workspace_id`). Only created when the agent saves a customisation (or when the app explicitly upserts a row).

| Column         | Type             | Notes                                                    |
| -------------- | ---------------- | -------------------------------------------------------- |
| `id`           | bigint unsigned  | `AUTO_INCREMENT`                                         |
| `account_id`   | bigint           | NOT NULL                                                 |
| `user_id`      | bigint           | NOT NULL                                                 |
| `config_id`    | tinyint unsigned | NOT NULL, Rails enum (e.g. `lnb: 1`)                     |
| `workspace_id` | int              | Nullable; supports future per-workspace prefs            |
| `config`       | json             | Nullable at DB level; `presence` validated on the model   |
| `created_at`   | datetime         | NOT NULL                                                 |
| `updated_at`   | datetime         | NOT NULL                                                 |

**Primary key:** `id` (single column).

**Indexes:**

- `UNIQUE (account_id, user_id, config_id, workspace_id)` -- at most one row per agent per config per workspace

**Engine:** InnoDB, utf8mb4

**Key decisions:**

- `config_id` is stored as `tinyint unsigned` (Rails enum integer), not a varchar
- `config` is native MySQL JSON
- `workspace_id` is part of the uniqueness key so Phase 2 / per-workspace customisation can reuse the same table without a migration

### Model: `AgentConfig`

**File:** `app/models/agent_config.rb`

```ruby
class AgentConfig < ApplicationRecord
  self.table_name = 'agent_configs'

  belongs_to_account
  belongs_to :user, class_name: 'User'

  enum config_id: { lnb: 1 }

  MODULE_PREFERENCES_CONFIG_KEYS = %w(lnb).freeze
  scope :module_preferences, -> { where(config_id: MODULE_PREFERENCES_CONFIG_KEYS) }

  validates :config_id, :config, presence: true
  validates :user_id, uniqueness: { scope: [:account_id, :config_id, :workspace_id] }

  before_validation :sanitize_config_for_storage, if: -> { MODULE_PREFERENCES_CONFIG_KEYS.include?(config_id) }

  after_save :clear_user_module_preferences_cache, if: -> { MODULE_PREFERENCES_CONFIG_KEYS.include?(config_id) }
  after_destroy :clear_user_module_preferences_cache, if: -> { MODULE_PREFERENCES_CONFIG_KEYS.include?(config_id) }

  private

  def sanitize_config_for_storage
    return unless config.is_a?(Hash) && config.key?('widgets')
    return unless config['widgets'].is_a?(Array)

    config['widgets'].map! { |w| w.slice(*DynamicUi::LnbConstants::WIDGET_PERSIST_KEYS) }
  end

  def clear_user_module_preferences_cache
    user.clear_module_preferences_cache
  end
end
```

**Key decisions:**

- Top-level model (not nested under `Agent`) with `User` `has_many :agent_configs, class_name: '::AgentConfig'`
- `MODULE_PREFERENCES_CONFIG_KEYS` gates sanitize + memcache bust so future non-preferences `config_id` values can share the table without those callbacks
- `sanitize_config_for_storage` slices each saved widget to `DynamicUi::LnbConstants::WIDGET_PERSIST_KEYS` (`identifier`, `pinned` only). That effectively strips nested `children` from the persisted JSON while LNB mode still derives child pinned state at merge time
- Incoming identifier and shape validation live in `DynamicUi::PreferenceValidation` (controller), not on the model

### LnbPrivilege

**File:** `components/dynamic_ui/lib/dynamic_ui/lnb_privilege.rb`

Encapsulates all privilege/feature checks for LNB widgets. Uses `extend self` so methods are callable as `LnbPrivilege.method_name(user, account)`.

**Structure:**

- **Public methods** (one per widget/child): `freddy?`, `dashboard?`, `tickets?`, `employees?`, `reports?`, etc.
- **Private shared helpers**: `any_workspace_privilege?`, `solutions_simple_visible?`, `show_kbase_insights_menu?`, `service_awareness_group_mode?`, `alert_nav_enabled?`, `itam_d42_ham_enabled?`, `itam_d42_sam_enabled?`

**Key design:**

- Each widget has its own named predicate (e.g., `tickets?`, `employees?`, `reports?`)
- `employees?` vs `journeys?` are mutually exclusive by account feature (`employee_onboarding`): only one of the two top-level widgets is visible, matching the `employees` / `journeys` identifiers in `LnbConstants`
- Parent visibility methods (`employees?`, `reports?`, `solutions?`) compose checks from child visibility or feature flags
- Shared helpers (used by multiple public methods) are `private` to prevent external calls
- `reports?` calls `report_post_incident?` and `report_documents?` directly, avoiding extra indirection

### LnbConstants

**File:** `components/dynamic_ui/lib/dynamic_ui/lnb_constants.rb`

Frozen hash defining the default LNB widget tree. Each widget has:

- `identifier` -- unique string key (includes **UX variants** so the FE does not infer mode from filtered children alone)
- `default_position` -- order when no saved prefs exist
- `locked` -- whether widget can be reordered/hidden by agent
- `privilege_check` -- lambda calling `LnbPrivilege.method?(u, a)`
- `children` (optional) -- nested child widgets

**Variant identifiers (examples):**

- **Employees vs journeys:** separate top-level widgets `employees` (employee onboarding feature) and `journeys` (legacy journeys menu). `LnbPrivilege` ensures only the applicable root is visible for the account.
- **Solutions:** parent `solutions` with children `solutions_v1`, `kbase`, and `kbase_insights` -- each child has its own identifier for label and routing.
- **Assets vs D42 ITAM:** separate roots `assets` (classic CMDB path) and `d42_assets` (Device42 ITAM path); privilege checks pick which tree appears.

`WIDGET_PERSIST_KEYS` (`identifier`, `pinned`) defines what is kept on save for LNB preferences.

Precomputed lookups computed once at class load:

- `LNB_LOOKUP` -- widgets indexed by identifier
- `LNB_IDS` -- ordered array of widget identifiers
- `LNB_CHILD_LOOKUPS` -- child widgets indexed by parent identifier
- `LNB_VALID_IDS` -- set of all valid identifiers (parents + children)

### WidgetConfig

**File:** `components/dynamic_ui/lib/dynamic_ui/widget_config.rb`

Registry that maps module type strings to their configs and lookups:

- `MODULE_MAP` -- `{ 'lnb' => LNB }`
- `LOOKUP_MAP` -- `{ 'lnb' => { lookup:, ids:, child_lookups: } }`
- `VALID_IDS_MAP` -- `{ 'lnb' => LNB_VALID_IDS }`
- `CHILDREN_INHERIT_PINNED` -- `{ 'lnb' => true }` (LNB children inherit pinned from parent)

### MergeService

**File:** `components/dynamic_ui/lib/dynamic_ui/merge_service.rb`

Core business logic for merging default widget configs with user preferences.

**Algorithm:**

1. **Merge with defaults:** Map saved widgets against default config, preserving saved order and pinned state. If no saved prefs, return full defaults (all pinned).
2. **Handle children:**
  - **LNB mode** (`children_inherit_pinned: true`): Children inherit pinned state from parent. Only order from saved prefs matters for children.
  - **Phase 2 mode** (`children_inherit_pinned: false`): Each child has independent pinned state.
3. **Gap items (new/missing widgets):** Defaults not in saved prefs are appended after saved rows in `default_ids` order, except widgets with `force_position: true` and a `position` (0-based index): those gap rows are inserted at `position` into the merged list (saved + appended non-forced gaps), shifting others down. If the identifier is already in saved prefs, `force_position` is ignored.
4. **Filter by access:** Remove widgets where `privilege_check` returns false. Filter children independently.
5. **Partition by pinned:** Final output splits into `[all pinned items] + [all unpinned items]`, preserving relative order within each group.

```ruby
def call
  widgets = merge_with_defaults(...)
  accessible = filter_by_access(widgets, ...)
  pinned, unpinned = accessible.partition { |w| w['pinned'] }
  pinned + unpinned
end
```

**Key behaviors:**

- Saved order is preserved for identifiers present in saved prefs. Non-forced gaps append after those rows. Forced-position gaps (`force_position: true`, not in saved prefs) insert at `position`.
- New module access grants appear as pinned (visible in LNB, not hidden behind "More")
- Lost access: widget removed from response; if access is restored, widget reappears at saved position
- All pinned items come first, then all unpinned items

### PreferencesController

**File:** `components/dynamic_ui/app/controllers/dynamic_ui/preferences_controller.rb`

Three actions:

- `**show`** (`GET /api/_/dynamic_ui/preferences/:module_type`) -- Returns merged+filtered widget list
- `**update`** (`PUT /api/_/dynamic_ui/preferences/:module_type`) -- Saves preferences, returns merged result
- `**destroy**` (`DELETE /api/_/dynamic_ui/preferences/:module_type`) -- Deletes saved prefs for that module type, returns merged defaults

Uses `requires_temp_feature` with `FEATURE_MAP` to gate access by module type (`lnb` → `:emb_lnb_customisation`).

`module_type` in the path is the string enum name (e.g. `lnb`); persistence uses `AgentConfig.config_ids`.

Validation/sanitization: `PreferenceValidation` on params; the model’s `sanitize_config_for_storage` persists only `WIDGET_PERSIST_KEYS` per widget.

### Caching (Memcache)

**File:** `lib/cache/memcache/agent_config.rb` (included on `User` via `include ::Cache::Memcache::AgentConfig`)

Memcache key: `MemcacheKeys.multi_key(:agent_module_prefs, account_id, user_id)` (see `config/memcached_keys.yml`).

```ruby
module Cache
  module Memcache
    module AgentConfig
      def module_preferences_from_cache
        @module_preferences_from_cache ||= begin
          key = MemcacheKeys.multi_key(:agent_module_prefs, account_id, id)
          MemcacheKeys.fetch_cas(key) do
            prefs = agent_configs.module_preferences.where(user_id: id)
            prefs.each_with_object({}) do |pref, hash|
              raw = pref.config
              hash[pref.config_id] = raw.is_a?(String) ? JSON.parse(raw) : raw
            end
          end
        end
      end

      def clear_module_preferences_cache
        MemcacheKeys.clear_with_cas(MemcacheKeys.multi_key(:agent_module_prefs, account_id, id))
        @module_preferences_from_cache = nil
      end
    end
  end
end
```

**Key decisions:**

- **One cache entry per user** holds all module-preference rows (for keys in `AgentConfig::MODULE_PREFERENCES_CONFIG_KEYS`), as a Hash keyed by `pref.config_id` (Rails enum string, e.g. `"lnb"`) → parsed `config` Hash
- No TTL -- raw prefs are ordering/`pinned` data only; MergeService evaluates privileges live
- Cache bust on `AgentConfig` `after_save` / `after_destroy` for module-preference configs (clears entire user entry)
- JSON normalization on read so consumers always see a Ruby Hash

### LnbHelper

**File:** `app/helpers/lnb_helper.rb`

Memoized helper that runs MergeService and returns the full response for embedding in the ERB page.

```ruby
module LnbHelper
  def bootstrap_lnb_preferences
    @_bootstrap_lnb_preferences ||= compute_lnb_preferences
  end
end
```

Gated by `current_account.emb_lnb_customisation?` feature flag.

### Routes

**File:** `components/dynamic_ui/config/routes.rb`

```ruby
DynamicUi::Engine.routes.draw do
  dynamic_ui_routes = proc do
    resources :preferences, param: :module_type, only: [:show, :update, :destroy]
  end

  private_routes_for(dynamic_ui_routes, { scope: '/dynamic_ui' })
end
```

### Privileges

**File:** `components/dynamic_ui/config/privileges.rb`

```ruby
Authority::Authorization::PrivilegeList.build do
  helpdesk_actions do
    resource :"dynamic_ui/preference"
  end
end
```

---

## Stored JSON (What FE Sends on PUT)

Array order = position. No explicit `position` key. For LNB, children are stripped before save (inherited from parent).

```json
{
  "widgets": [
    { "identifier": "tickets", "pinned": true },
    { "identifier": "dashboard", "pinned": true },
    { "identifier": "problems", "pinned": false },
    { "identifier": "changes", "pinned": true }
  ]
}
```

## Response Format (Same for Window Attribute and GET API)

```json
{
  "widgets": [
    { "identifier": "tickets", "pinned": true, "locked": false,
      "children": [
        { "identifier": "ticket_list", "pinned": true, "locked": false },
        { "identifier": "ticket_kanban", "pinned": true, "locked": false }
      ]
    },
    { "identifier": "dashboard", "pinned": true, "locked": false },
    { "identifier": "changes", "pinned": true, "locked": false },
    { "identifier": "admin", "pinned": true, "locked": true },
    { "identifier": "problems", "pinned": false, "locked": false }
  ]
}
```

Note: All pinned items appear first, then all unpinned items. `locked: true` items (settings, admin) cannot be reordered/hidden.

---

## Cache Invalidation

### Minimal -- Only on Agent Save/Delete


| Event                               | Cache Bust? | Why                         |
| ----------------------------------- | ----------- | --------------------------- |
| Agent saves prefs (PUT API)         | **Yes**     | `after_save` callback       |
| Agent resets prefs (DELETE API)      | **Yes**     | `after_destroy` callback    |
| Admin changes agent privilege       | No          | MergeService evaluates live |
| Admin toggles feature flag          | No          | MergeService evaluates live |
| Agent role reassignment             | No          | MergeService evaluates live |
| New widget deployed in WidgetConfig | No          | MergeService handles gaps   |


---

## Edge Cases

### Agent never had access, then gains access (not in saved prefs)

1. Agent customized LNB without `tickets` (didn't have `manage_tickets`)
2. Admin grants `manage_tickets`
3. MergeService treats `tickets` as a gap (appended, or inserted at `position` if `force_position` is set on that widget) with `pinned: true`
4. `filter_by_access` passes (agent now has access)
5. `tickets` appears in the merged response, pinned

### Agent had access, lost it, then regains it (still in saved prefs)

1. Agent customized LNB with `tickets` at position 0
2. Admin removes `manage_tickets` → `filter_by_access` removes `tickets`
3. Admin re-grants → `tickets` reappears at saved position with saved pinned state

### New widget deployed in WidgetConfig

1. Deploy adds `some_new_module` to LnbConstants
2. Agent's saved prefs don't contain it
3. MergeService appends it (or inserts at `position` when `force_position: true` on that widget) with `pinned: true` for the gap row
4. Widget appears visible in LNB; if the user later saves prefs including that id, order follows the saved list

### Widget removed from WidgetConfig in deploy

MergeService's `merge_with_defaults` filters out identifiers not in `default_ids`. Widget silently disappears. Saved prefs still reference it (harmless, ignored on next read).

### Unpinned item ordering

When agent unpins items, final response groups all pinned items first, then all unpinned items. Relative order within each group is preserved based on saved preferences + default order for gap items.

---

## Files Summary

### Component Files (`components/dynamic_ui/`)


| File                                                           | Purpose                                              |
| -------------------------------------------------------------- | ---------------------------------------------------- |
| `lib/dynamic_ui/lnb_privilege.rb`                              | Privilege predicates for each LNB widget             |
| `lib/dynamic_ui/lnb_constants.rb`                              | Default LNB widget tree + precomputed lookups        |
| `lib/dynamic_ui/widget_config.rb`                              | Module type registry (maps to configs/lookups)       |
| `lib/dynamic_ui/merge_service.rb`                              | Core merge + filter + partition logic                |
| `app/controllers/dynamic_ui/preferences_controller.rb`         | GET / PUT / DELETE API actions                       |
| `db/migrate/20260406603131_create_agent_configs.rb`            | Table creation migration                             |
| `config/routes.rb`                                             | Engine routes for preferences                        |
| `config/privileges.rb`                                         | `helpdesk_actions` privilege for preference resource |


### Files Outside Component


| File                                            | Purpose                                         |
| ----------------------------------------------- | ----------------------------------------------- |
| `app/models/agent_config.rb`                   | Preferences row model, sanitize, cache bust      |
| `app/helpers/lnb_helper.rb`                     | Memoized MergeService call for window attribute |
| `lib/cache/memcache/agent_config.rb`           | Per-user `agent_module_prefs` fetch/clear        |


---

## Phase 2: Detail Layout Customisation

Same table, same API, same controller, same MergeService. Phase 2 additions:

**BE:** Add WidgetConfig constants for `ticket_details`, `problem_details`, `change_details`, `release_details` with `children_inherit_pinned: false`. Add corresponding helper methods and window attributes.

**FE:** Add render constants for each module's widgets + detail layout customisation panel UI.

Zero new migrations. Zero new controllers. MergeService handles `children_inherit_pinned` modes:

- `true` (LNB): children inherit pinned from parent, children stripped from PUT payload
- `false` (Phase 2): each child has independent pinned state

---

### FE Data Flow

```mermaid
sequenceDiagram
    participant Agent
    participant React as React_MFE
    participant Window as window.REACT_LNB_ATTRIBUTES
    participant API as BE_API
    participant MS as MergeService
    participant Cache as Memcache
    participant DB as DB

    Note over Agent,DB: Page Load (ZERO API calls)
    Agent->>React: Open page
    React->>Window: Read REACT_LNB_ATTRIBUTES
    React->>React: enrichWithRenderConfig -> Render LNB

    Note over Agent,DB: Edit + Save
    Agent->>React: Drag reorder + toggle pinned
    React->>API: PUT /api/_/dynamic_ui/preferences/lnb
    API->>DB: UPSERT + bust Memcache
    API->>MS: MergeService.call
    API-->>React: JSON payload including widgets array
    React->>React: Re-render LNB

    Note over Agent,DB: Reset to Default
    Agent->>React: Click Reset
    React->>API: DELETE /api/_/dynamic_ui/preferences/lnb
    API->>DB: DELETE + bust Memcache
    API->>MS: MergeService.call (defaults)
    API-->>React: Default widget list (all pinned)
```



---

## Key Implementation Decisions & Fixes

### 1. config_id: Rails enum

**Decision:** Use `enum config_id: { lnb: 1 }` on `AgentConfig` (column `config_id`), with API paths still using the string `config_id` (`lnb`).

**Why:** Small integer in the DB, standard Rails enum behavior, and room for Phase 2 config types in the same table without new columns.

### 2. JSON column (native) vs text + serialize

**Decision:** Use native MySQL `json` column type (`config`) instead of `text` with `serialize`.

**Why:** Native JSON provides DB-level validation, direct query support, and avoids double-parsing. No `serialize` declaration is needed on `AgentConfig`.

### 3. Nullable `config` at DB level

**Decision:** `config json` nullable at DB level, `validates :config, presence: true` on the model.

**Why:** Same migration-tool constraint as above: nullable JSON avoids dummy-row issues; the model enforces non-null for real saves.

### 4. Primary key: single column vs composite

**Decision:** `PRIMARY KEY (id)` -- single column.

**Why:** Composite PK `(id, account_id)` caused `ActiveRecord::UnknownPrimaryKey` errors with Rails 7 without careful model setup. Single PK with `UNIQUE (account_id, user_id, config_id, workspace_id)` preserves uniqueness with simpler Rails integration.

### 5. MergeService gap item placement

**Decision:** Gap items (widgets in defaults but not in saved prefs) are **appended** after saved rows in `default_ids` order. Opt-in: set `force_position: true` and `position` (0-based) on a top-level widget hash in `LnbConstants` to **insert** that gap at `position` into the merged list (saved + appended non-forced gaps), shifting other rows down. If the identifier exists in saved prefs, `force_position` is ignored.

**Why:** Most new widgets stay at the end unless product explicitly pins a slot via `force_position`.

### 6. Pinned/unpinned partition

**Decision:** Final response partitions widgets into `[all pinned] + [all unpinned]`.

**Why:** When an agent unpins an item, it should move to the end (after all pinned items), not stay in its original position. `Array#partition` preserves relative order within each group.

### 7. Memcache JSON normalization

**Decision:** Normalize `row.config` to a parsed Hash when populating the cache.

**Why:** Native JSON column can return a String in some scenarios. Normalizing at cache-population time ensures MergeService and all consumers always receive a Ruby Hash, avoiding repeated `JSON.parse` calls.

### 8. LNB children inherit pinned from parent

**Decision:** `CHILDREN_INHERIT_PINNED['lnb'] = true` -- LNB children always inherit pinned state from their parent widget.

**Why:** When a parent is unpinned (moved to "More"), all its children should also be hidden. Children's pinned state is derived at merge time, not stored. `sanitize_config_for_storage` keeps only `WIDGET_PERSIST_KEYS` per top-level widget, so nested `children` are not persisted for LNB.

### 9. LnbPrivilege naming convention

**Decision:** Methods omit the `lnb`_ prefix (e.g., `tickets?` not `lnb_tickets?`). Thin wrapper methods inlined.

**Why:** Module name `LnbPrivilege` already scopes to LNB. Called as `LnbPrivilege.tickets?(u, a)` which reads clearly. Intermediate helpers (`employees_parent_visible?`, `reports_parent_visible?`, etc.) were inlined into their only caller, reducing indirection. Private shared helpers (`any_workspace_privilege?`, `solutions_simple_visible?`, etc.) remain for reuse across multiple public methods.

### 10. Assets: separate roots for CMDB vs D42 ITAM

**Decision:** `LnbConstants` defines two top-level widgets: `assets` (classic CMDB tree) and `d42_assets` (Device42 ITAM tree), each with its own children and `LnbPrivilege` wiring.

**Why:** The classic LNB switches whole subtrees by mode; distinct identifiers let the FE map labels ("Assets" / "CMDB" vs "ITAM") and routes without overloading one parent. Child-level checks (`inventory?`, `cloud_assets?`, `d42_inventory?`, etc.) still reflect D42 vs non-D42 behavior.

---

## FE label and icon mapping (identifiers)

Human-readable strings and icons still live in the FE. The BE does **not** send labels. It **does** send **distinct `identifier` values** wherever the classic LNB would have switched meaning without a stable key (employees vs journeys, solutions modes, CMDB vs D42 assets). The FE maps `identifier` → copy, icon, and route from render constants.

### Rule 1: Employees vs Journeys

Only one of these roots appears in the merged list; `LnbPrivilege` gates by `employee_onboarding`.

| `identifier` (root) | Typical label / icon |
| ------------------- | -------------------- |
| `employees`         | Employees            |
| `journeys`          | Journeys             |

**FE rule:** Map the root `identifier` directly. Do **not** infer Employees vs Journeys from child presence.

### Rule 2: Dashboard — single vs nested

Unchanged: children `this_helpdesk` and `msp_dashboard`.

**FE rule:** If only `this_helpdesk` remains after filtering, render a flat "Dashboard" link. If `msp_dashboard` is present, render the MSP group (e.g. "This Helpdesk" / "All Helpdesks") per product copy.

### Rule 3: Solutions — child identifiers

Parent is always `solutions`. Children use explicit keys:

| Child `identifier`   | Role |
| -------------------- | ---- |
| `solutions_v1`       | Classic "Solutions" / primary solutions entry when applicable |
| `kbase`              | Knowledge base |
| `kbase_insights`     | Knowledge insights |

**FE rule:** Map each visible child by its `identifier` to the correct label and route. When only one child remains after filtering, you may collapse to a single link (same general pattern as other parents), but the **child id** (e.g. `solutions_v1` vs `kbase`) still determines which copy and URL to use—do not assume "only kbase" always means "Solutions" label; use the identifier.

### Rule 4: Assets — `assets` vs `d42_assets`

| Root `identifier` | Typical label |
| ----------------- | ------------- |
| `assets`          | Assets / CMDB (classic tree) |
| `d42_assets`      | ITAM (D42 tree) |

**BE rule:** Root `privilege_check` for `assets` and `d42_assets` mirrors classic `agent_tabs`: the parent is permitted when **any** of its subtrees is permitted — e.g. contracts or purchase orders without `view_ci` / HAM/SAM still yields a visible root (children are filtered independently by `MergeService`).

**FE rule:** Map the root `identifier` to the correct top-level label and icon. Child identifiers (`inventory`, `cloud_assets`, `d42_inventory`, etc.) map to their own rows. BE filtering removes unavailable children (e.g. D42 vs non-D42).

### Rule 5: Tickets — single vs nested

**FE rule:** If the `tickets` widget has multiple visible children, render as a group; if one child, a flat link. Identifiers: `ticket_list`, `ticket_kanban`.

### Rule 6: Reports — single vs nested

**FE rule:** Count visible children (`new_analytics`, `fr_projects_analytics`, `standard_reports`, etc.). One child → flat "Reports" link; more → group with submenu.

### General FE pattern

For parents with children: after privilege filtering, **one visible child** usually means a **flat** parent link (classic LNB). **Variant naming** is driven by the **BE `identifier`** (`employees` / `journeys`, `solutions_*`, `assets` / `d42_assets`), not by inferring product mode from which children happened to survive the filter.