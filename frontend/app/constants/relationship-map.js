const API_MAPPING = {
    UPSTREAM_LINK_TYPE: 'up',
    DOWNSTREAM_LINK_TYPE: 'down'
}

const MAP_DIMENSIONS = {
    MAP_VERTICAL_MARGIN_PERCENT: 25,
    MAP_HORIZONTAL_MARGIN_PERCENT: 10,
    SVG_MIN_HEIGHT: 690,
    SVG_MIN_WIDTH: 1430,
    BUFFER: 50
}

const RTL_LOCALES = ['ar', 'he'];

const MAP_PROPERTIES = {
    NODE_ICON_SIZE: 32,
    LINK_STROKE_WIDTH: 1.5,
    TRANSPARENT_LINK_STROKE_WIDTH: 4,
    NODE_SIZE: [150, 185],
    MAX_NODE_NAME_CHAR: 14,
    ARROW_HEAD : '▸',
    ARROW_TAIL : '.',
    MAP_SCALE : [1/8, 500],
    RESET_DURATION: 750,
    ZOOM_DURATION: 250,
    ZOOM_IN_MULTIPLIER: 2,
    ZOOM_OUT_MULTIPLIER: 0.5
}


const NODE_PROPERTIES = {
    NODE_TYPE_ASSET: 'asset',
    NODE_TYPE_SERVICE: 'services',
    NODE_TYPE_CUSTOM_ASSET: 'custom',
    NODE_TYPE_APPLICATION: 'application',
    CIRCULAR_BOX_BORDER_RADIUS: 16,
    SQUARE_BOX_BORDER_RADIUS: 8,
    HOVER_BOX_BORDER_RADIUS: 20,
    HOVER_BOX_WIDTH: 150,
    HOVER_BOX_PADDING: 6,
    MAX_INCIDENT_COUNT: 99,
    INCIDENT_POSITION: {
        rtl: 6,
        ltr: -38
    }
}

const ROOT_NODE_PROPERTIES = {
    TEXT_OFFSET: 22, //16px icon + 6px padding
    BOX_PADDING: 50,  //16px icon + 6px padding + 14px*2 border radius
    MAX_NODE_NAME_CHAR: 18,
    INDEX: 0,
    INCIDENT_POSITION: {
        rtl: 4,
        ltr: -36
    }
}

// This map is required to group and display icons without iteration
const ASSET_TYPE_ID_TO_ICON_MAP = {
    105000000000000: 'services',
    110000000000000: 'cloud',
    115000000000000: 'hardware',
    125000000000000: 'consumable',
    130000000000000: 'network',
    135000000000000: 'document',
    140000000000000: 'others',
    115005000000000: 'computer',
    115010000000000: 'storage',
    115015000000000: 'datacenter',
    115020000000000: 'mobile-devices',
    115025000000000: 'monitor',
    115030000000000: 'printer',
    115035000000000: 'projector',
    115040000000000: 'scanner',
    115045000000000: 'router',
    115050000000000: 'switch',
    115055000000000: 'access-point',
    115060000000000: 'firewall',
    115065000000000: 'other-devices',
    105005000000000: 'services', // business services
    105010000000000: 'services', // IT services
    110005000000000: 'aws',
    115005005000000: 'computer', // desktop
    115005010000000: 'laptop',
    115005015000000: 'server',
    115010005000000: 'storage', // disk
    115015005000000: 'datacenter', // rack
    115015010000000: 'datacenter', // ups
    115020005000000: 'mobile-devices', // mobile
    115020010000000: 'mobile-devices', // tablet
    105005005000000: 'services', // sales service
    105005010000000: 'services', // support service
    105010005000000: 'services', // email service
    105010010000000: 'services', // backup service
    105010015000000: 'services', // hosting service
    110005005000000: 'aws', // ec2
    110005010000000: 'aws', // rds
    110005015000000: 'aws', // ebs
    115065005000000: 'snmp',
    115005015005000: 'server', // unix server
    115005015010000: 'server', // aix server
    115005015015000: 'server', // solaris server
    115005015020000: 'server', // vmware server
    115005015025000: 'server' // windows server
}

const MAP_LEVEL_CHOICES = [
	{
		level: 1
	},
	{
		level: 2
	},
	{
		level: 3
	},
	{
		level: 4
	},
	{
		level: 5
	}
];

const MAP_ORIENTATION = {
	vertical : {
		label: 'fs.assets.relationship_map.map_settings.vertical'
	},
	horizontal : {
		label: 'fs.assets.relationship_map.map_settings.horizontal'
	},
};

const ADD_MODAL_PROPERTIES = {
    ASSET_TYPE_URL: 'asset_types?per_page=1000',
    ASSET_LIST_URL: 'nodes',
    NODE_SEARCH_URL: 'search/autocomplete',
    ASSET_SEARCH_URL: 'assets/search',
    SOFTWARE_SEARCH_URL: 'applications',
    RELATIONSHIP_TYPE_URL: 'relationship_types?per_page=100',
    BULK_API_POLLING_INTERVAL: 1000,
    SEARCH_DEBOUNCE_INTERVAL: 350,
    MIN_SEARCH_LENGTH: 1,

    COLUMNS: [
        {
            label: '',
            valuePath: 'isSelected',
            sortable: false,
            cellComponent: 'relationship-map/table-components/checkbox',
            width: '28px',
            cellClassNames: 'check-box-cell',
            classNames: 'check-box-header'
      
        },
        {
            label: 'fs.common.name',
            valuePath: 'name',
            sortKey: 'nodeName',
            sortable: false,
            classNames: 'node-name-header',
            cellClassNames: 'node-name-cell',
            cellComponent: 'relationship-map/table-components/node-name'
        },
        {
            label: 'fs.assets.relationship_map.add_modal.relationship_type',
            valuePath: 'relationship_type',
            sortKey: 'relType',
            sortable: false,
            classNames: 'rel-type-header',
            cellClassNames: 'rel-type-cell',
            cellComponent: 'relationship-map/relationship-type-component'
        }
    ],

    ENTITY_TYPES : [
        {
            name: 'fs.common.asset',
            namePlural: 'fs.common.assets',
            value: 'asset',
            searchDomain: 'assets'
        },
        {
            name: 'fs.common.requester',
            name_msp:'fs.modules.Contact',
            namePlural: 'fs.common.requesters',
            namePlural_msp: 'fs.modules.Contacts',
            value: 'requester',
            searchDomain: 'requesters',
        },
        {
            name: 'fs.common.agent',
            namePlural: 'fs.common.agents',
            value: 'agent',
            searchDomain: 'itil_agents',
        },
        {
            name: 'fs.common.department',
            name_msp: 'fs.common.department_msp',
            namePlural: 'fs.common.departments',
            namePlural_msp: 'fs.common.departments_msp',
            value: 'department',
            searchDomain: 'departments'
        },
        {
            name: 'fs.applications.list.software',
            name_msp: 'fs.applications.list.software',
            namePlural: 'fs.applications.list.software',
            namePlural_msp: 'fs.applications.list.software',
            value: 'application',
            searchDomain: 'applications'
        }
    ],

    SOFTWARE_STATUS_LIST: [
        {
            name: 'fs.applications.list.status_map.managed',
            value: 'managed'
        },
        {
            name: 'fs.applications.list.status_map.ignored',
            value: 'ignored'
        },
        {
            name: 'fs.applications.list.status_map.restricted',
            value: 'restricted'
        },
        {
            name: 'fs.applications.list.status_map.discovered',
            value: 'discovered'
        },
        {
            name: 'fs.applications.list.status_map.disabled',
            value: 'disabled'
        },
        {
            name: 'fs.applications.list.status_map.in_review',
            value: 'in_review'
        }
    ],

    DEFAULT_ASSET_NODE_TYPE : {
        name: 'fs.assets.relationship_map.add_modal.all_assets',
        default: true
    },

    DEFAULT_SOFTWARE_NODE_TYPE : {
        name: 'fs.applications.list.all_software',
        default: true
    },

    BULK_API_STATUS: {
        IN_PROGRESS: 'in progress',
        QUEUED: 'queued',
        FAILED: 'failed',
        SUCCESS: 'success',
        PARTIAL: 'partial'
    }
};

const ENTITY_TYPE = {
    SERVICE: 'service',
    ASSET: 'asset',
    SOFTWARE: 'application',
    DEPARTMENT: 'department',
    AGENT: 'agent',
    REQUESTER: 'requester'
}

const ENTITY_TYPE_NOT_FOUND_IMG = {
    ENTITY_SEARCH: "/a/assets/images/empty-states/no-child-search.svg",
    [ENTITY_TYPE.ASSET]: "/a/assets/images/empty-states/no-assets.svg",
    [ENTITY_TYPE.SOFTWARE]: "/a/assets/images/empty-states/no-softwares.svg",
    [ENTITY_TYPE.AGENT]: "/a/assets/images/empty-states/no-agents.svg",
    [ENTITY_TYPE.REQUESTER]: "/a/assets/images/empty-states/no-requesters.svg",
    [ENTITY_TYPE.DEPARTMENT]: "/a/assets/images/empty-states/no-departments.svg",
};

const ENTITY_URL = {
    [ENTITY_TYPE.ASSET]: '/cmdb/items/',
    [ENTITY_TYPE.SOFTWARE]: '/a/applications/',
    [ENTITY_TYPE.AGENT]: '/agents/',
    [ENTITY_TYPE.REQUESTER]: '/itil/requesters/',
    [ENTITY_TYPE.DEPARTMENT]: '/itil/departments/'
};

const DETAILS_MODAL_PROPERTIES = {
    ISSUE_COUNT_URL: 'assets/${id}/issues',
    ISSUES_URL: 'assets/${id}/requests?request_type=${module}&page=${page}&per_page=${perPage}',
    CARD_COMPONENT_PATH: 'relationship-map/relationship-details/asset-details/unresolved-issues/tabs',
    SERVICE_TICKETS_FETCH_URL: 'services/${id}/tickets?filter=all_tickets&query_hash=${queryHash}&include=${include}&order_by=updated_at&order_type=desc&page=${page}&per_page=${perPage}',
    SERVICE_CHANGES_FETCH_URL: 'services/${id}/changes?filter_name=unresolved&query_hash=${queryHash}&order_by=updated_at&order_type=desc&page=${page}&per_page=${perPage}',
    SERVICE_TICKETS_COUNT_URL: 'services/${id}/tickets?filter=all_tickets&query_hash=${queryHash}&only=count',
    SERVICE_CHANGES_COUNT_URL: 'services/${id}/changes?filter_name=unresolved&query_hash=${queryHash}&order_by=updated_at&order_type=desc&only=count',
    TABS: [
        {
            label: 'fs.modules.Tickets',
            module: 'tickets',
            countKey: 'tickets_count',
            card: 'tp-card'
        },
        {
            label: 'fs.modules.changes',
            module: 'changes',
            countKey: 'changes_count',
            card: 'cr-card'
        },
        {
            label: 'fs.modules.problems',
            module: 'problems',
            countKey: 'problems_count',
            card: 'tp-card'
        },
        {
            label: 'fs.modules.releases',
            module: 'releases',
            countKey: 'releases_count',
            card: 'cr-card'
        },
    ],
    BANNER_TYPE: {
        minor: 'success',
        standard: 'blue',
        major: 'warning',
        emergency: 'error',
        retrospective: 'error',
        significant: 'warning',
        pre_approved: 'success',
        normal: 'blue',
        default: 'blue'
    }
}

export {
    API_MAPPING,
    MAP_DIMENSIONS,
    MAP_PROPERTIES,
    ENTITY_TYPE,
    ENTITY_TYPE_NOT_FOUND_IMG,
    ENTITY_URL,
    NODE_PROPERTIES,
    ASSET_TYPE_ID_TO_ICON_MAP,
    MAP_LEVEL_CHOICES,
    ADD_MODAL_PROPERTIES,
    DETAILS_MODAL_PROPERTIES,
    ROOT_NODE_PROPERTIES,
    RTL_LOCALES,
    MAP_ORIENTATION
};