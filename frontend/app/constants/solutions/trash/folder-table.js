import { TABLE_CONFIG as DEFAULT_TABLE_CONFIG } from 'freshservice/constants/module-table';

const TRASH_FOLDER_TABLE_COLUMNS = [
  {
    label: 'fs.common.name',
    valuePath: 'name',
    name: 'title',
    isSortable: false,
    headerCellClassNames: 'cell-article-header-title',
    cellClassNames: 'cell-article-item-title ellipsis',
    cellComponent: 'module-solutions/trash/trash-table/table-cells/name-cell',
  },
  {
    label: 'fs.common.location',
    valuePath: 'category_name',
    name: 'location',
    isSortable: false,
    headerCellClassNames: 'cell-article-header-location ellipsis',
    cellClassNames: 'cell-article-item-location ellipsis',
    cellComponent: 'module-solutions/trash/trash-table/table-cells/location-cell',
  },
  {
    label: 'fs.solutions.trash.table.deleted_by',
    valuePath: 'updated_by',
    name: 'deletedBy',
    isSortable: false,
    headerCellClassNames: 'cell-article-header-deleted-by ellipsis',
    cellClassNames: 'cell-article-item-deleted-by ellipsis',
    cellComponent: 'module-solutions/trash/trash-table/table-cells/deleted-by-cell'
  },
  {
    label: 'fs.solutions.trash.table.deleted_on',
    valuePath: 'updated_at',
    name: 'deletedOn',
    isSortable: true,
    sortKey: 'updated_at',
    headerCellClassNames: 'cell-article-header-deleted-on',
    cellClassNames: 'cell-article-item-deleted-on',
    cellComponent: 'ui-components/ember-table-wrapper/common-cell-components/date-cell',
    dateOnly: false,
  },
  {
    label: 'fs.solutions.trash.table.actions',
    valuePath: 'actions',
    name: 'actions',
    isSortable: false,
    headerCellClassNames: 'cell-article-header-actions',
    cellClassNames: 'cell-article-item-actions',
    cellComponent: 'module-solutions/trash/trash-table/table-cells/trash-actions',
  },
];

const TABLE_CONFIG = {
  ...DEFAULT_TABLE_CONFIG,
  TABLE_COLUMN_WIDTHS: {
    title: 256,
    deletedBy: 172,
    deletedOn: 204,
    location: 240,
    actions: 96,
  },
};

export { TRASH_FOLDER_TABLE_COLUMNS, TABLE_CONFIG };
