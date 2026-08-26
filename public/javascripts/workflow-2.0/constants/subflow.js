window.SUBFLOW = {
    TYPE: 3,
    NAME: 'subflow',
    NODE_TYPE: 'SUBFLOW',
    NODE_RANGE_ID: 11001,
    NODES: ['INPUT', 'PLACEHOLDER', 'OUTPUT'],

    NODE_NAMES: {
        'INPUT': 'input',
        'PLACEHOLDER': 'placeholder', 
        'OUTPUT': 'output'
    },

    CONFIG_TYPES: {
        1: 'string',
        2: 'number',
        3: 'boolean',
        // 4: 'array',
        5: 'object'
    },
    
    FIELD_CONFIG_MAPPING: {
        1: { operatortype: 'text', domtype: 'text' },
        2: { operatortype: 'numeric', domtype: 'number' },
        3: { operatortype: 'checkbox', domtype: 'checkbox' }
    },
    
    DB_NAME: 'SUBFLOW_DEF',
    MAX_CONFIG: 15
};