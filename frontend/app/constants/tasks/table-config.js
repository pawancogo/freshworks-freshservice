import { TABLE_CONFIG as DEFAULT_TABLE_CONFIG } from 'freshservice/constants/module-table';

const TABLE_CONFIG = {
  ...DEFAULT_TABLE_CONFIG,

  LOCAL_STORAGE_KEY: 'tasksListTableHeaders',

  PER_PAGE: 30,

  FIXED_COLS_DRAG_HANDLE_COLUMN: {
    ...DEFAULT_TABLE_CONFIG.FIXED_COLS_DRAG_HANDLE_COLUMN,
    hidden: false // Setting `false` enables the drag-drop freeze columns interaction
  },

  SORTABLE_COLUMNS: ['created_at', 'due_date', 'status'],

  SORTABLE_COLUMNS_PROJECTS: ['created_at', 'due_date'],

  BULK_RESTRICT_PARENT_TYPES: ['0', '101'], //  All & Project

  TABLE_COLUMN_WIDTHS: {
    display_id: 120,
    title: 390,
    status: 120,
    assigned_to: 220,
    created_at: 160
  },

  MANDATE_COLUMNS: ['title'],

  CELL_COMPONENTS_MAP: {
    title: 'module-tasks/list/ember-table-components/title-cell',
    status: 'module-tasks/list/status-dropdown',
    assigned_to: 'ui-components/assign-to',
    created_at:
      'ui-components/ember-table-wrapper/common-cell-components/date-cell',
    due_date:
      'module-tasks/list/ember-table-components/due-date-cell',
    planned_start_date:
      'ui-components/ember-table-wrapper/common-cell-components/date-cell',
    planned_end_date:
      'ui-components/ember-table-wrapper/common-cell-components/date-cell',
    custom_checkbox:
      'ui-components/ember-table-wrapper/common-cell-components/checkbox-value-cell',
    workspace_id: 'module-itil-common/ember-table-components/workspace-cell'
  }
};

export default TABLE_CONFIG ;
