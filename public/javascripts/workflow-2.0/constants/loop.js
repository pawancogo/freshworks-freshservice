window.LOOP = {
    TYPE: 4,
    NODE_TYPE: 'LOOP_BLOCK',
    NODE_NAMES: {
        LOOP_BLOCK: 'loop_block',
        FOR_LOOP: 'for_loop',
        DO_WHILE_LOOP: 'do_while_loop'
    },
    INCOMPATIBLE_MODULES: {
        application_user: true,
        asset: true,
        alert: true
    },
    BRANCH_LIMIT: 3,
    SUBFLOWS_LIMIT: 5,
    TYPE_CONFIG: {
        11002: {
            name: 'for-each',
            value: 'for_each'
        },
        11003: {
            name: 'do-until',
            value: 'do_until'
        }
    },
    TYPE_CONFIG_INVERTED: {
        'for-each': 11002,
        'do-until': 11003
    },
    SR_FIELD_TYPES: {
        502: 'multi_lookup',
        1019: 'multi_select_dropdown'
    },
    ASSOCIATED_MODULE_MAP: {
        itil_changes: 'change',
        itil_change_causes: 'change',
        itil_problems: 'problem',
        tickets_caused: 'ticket',
        tickets: 'ticket',
        minor_tickets: 'ticket',
        successor_tickets: 'ticket'
    },
    DO_UNTIL_GRID_ID: 'C999R1',
    FIELD_CONFIG_MAPPING: {
        ticket: {
            parentType: "ticket_fields",
            multilevelKey: "Ticket Fields",
        },
        change: {
            parentType: "change_fields",
            multilevelKey: "Change Fields",
        }
    }
};
