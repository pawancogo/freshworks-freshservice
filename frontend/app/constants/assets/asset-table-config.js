import { TABLE_CONFIG as DEFAULT_TABLE_CONFIG } from 'freshservice/constants/module-table';
import { CLOUD_ASSET_REF_ID } from './cloud-assets-list-view';

const TABLE_CONFIG = {
    ...DEFAULT_TABLE_CONFIG,

    FIXED_COLS_DRAG_HANDLE_COLUMN: {
        ...DEFAULT_TABLE_CONFIG.FIXED_COLS_DRAG_HANDLE_COLUMN
    },
    TABLE_COLUMN_WIDTHS: {
        name: 250
    },
    DEFAULT_COLUMN_WIDTH: 200,
    DEFAULT_CELL_COMPONENT: 'ui-components/ember-table-wrapper/common-cell-components/default-cell',
    DEFAULT_CHECKBOX_COLUMN: null,
    MANDATE_COLUMNS: ['display_id', 'name', 'status', 'impact'],
    CELL_COMPONENTS_MAP: {
        name: 'module-itam/common/ember-table-components/asset-name-cell',
        workspace: 'module-itil-common/ember-table-components/workspace-cell',
        checkbox: 'module-itam/common/ember-table-components/custom-boolean-cell',
        date: 'ui-components/ember-table-wrapper/common-cell-components/date-cell',
        custom_date: 'ui-components/ember-table-wrapper/common-cell-components/date-cell'
    },
    SEARCH_MIN_LEN: 2,
    ADMIN_PAGE: '',
    RESTRICT_HEADER_SORT: {
        workspace: 1,
        paragraph: 1,
        lookup: 1
    }
};

const RESTRICTED_FIELDS = new Set([ 'description', 'assigned_on' ]);

const ASSET_FIELD_ID_MAP = {
    user_id: 'used_by',
    asset_type_id: 'ci_type_name',
    workspace: 'workspace_id'
};

const DEFAULT_TABLE_HEADER = {
    'nested': null, 'selected': true, 'fixed': false, 'field_type': null, 'date_only': null,
    'frozen': false, 'include': null, 'is_sortable': true, 'default': true
};

const DEFAULT_TABLE_HEADERS = (intl, refId, entity) => {
    // if refId is null, then its root level entity
    const headers = {
        [CLOUD_ASSET_REF_ID]: [ // default columns for cloud assets
            { name: 'name' },
            { name: 'ci_type_name', label: 'fs.common.asset_type', key : 'ci_type_name' },
            { name: 'cloud_last_audit_date', defaultTypeField: true },
            { name: 'region', defaultTypeField: true},
            { name: 'cd_availability_zone', defaultTypeField: true }
        ]
    };
    return headers[refId].map((col, i) => {
        if (col.defaultTypeField) {
            // If default type field then we need to append the entity.id in the name;
            col.label = `fs.assets.list.${col.name}`;
            col.name = `${col.name}_${entity?.id}`;
            col.key = `typeFields.${col.name}`;
        }
        return {
            ...DEFAULT_TABLE_HEADER,
            name: col.name,
            id: col.name,
            position: i + 1,
            fixed: col.name === 'name',
            frozen: col.name === 'name', 
            label: intl.t(col.label || `fs.assets.list.${col.name}`),
            key: col.key || col.name
        }
    });
};

export {
    TABLE_CONFIG,
    ASSET_FIELD_ID_MAP,
    RESTRICTED_FIELDS,
    DEFAULT_TABLE_HEADERS
}