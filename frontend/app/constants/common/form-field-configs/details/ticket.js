import { DEFAULT_ENTITY_FIELD_CONFIG } from 'freshservice/constants/common/form-field-configs/details/default';
import { MINI_PARA_MAX_CHAR } from 'freshservice/constants/tickets/common';

import deepMerge from 'deepmerge';

// Field config for ticket entity, This should extend DEFAULT_ENTITY_FILED_CONFIG so that we will get default entity field config + config specific to new ticket page
const TICKET_DETAILS_FIELD_CONFIG = deepMerge(DEFAULT_ENTITY_FIELD_CONFIG, {
	'default_priority': {
        fieldClasses: 'inline-split priority-field',
        position: -13
    },
	'default_status': {
        fieldClasses: 'inline-split',
        position: -12
    },
    'default_source': {
        fieldClasses: 'inline-split',
        position: -11
    },
    'default_ticket_type': {
        fieldClasses: 'inline-split',
        nestedFieldLevelOne: {
		      fieldClasses: 'inline-split section-parent-field',
		      fieldOptions: { allowClear: false }
	      },
        position: -10,
        allowNull: false,
        fieldOptions: {
            allowClear: false
        },
        optionLabelPath: 'label'
    },
    'default_urgency': {
        fieldClasses: 'inline-split',
        position: -9
    },
    'default_impact': {
        fieldClasses: 'inline-split',
        position: -8
    },
    'default_group': {
        position: -7
    },
    'default_agent': {
        position: -6
    },
    'default_department': {
        position: -5
    },
    'default_category': {
        position: -4
    },
    'default_planned_start_date': {
        position: -3
    },
    'default_planned_end_date': {
        position: -2
    },
    'default_planned_effort': {
        placeholder: 'fs.common.effort_placeholder',
        position: -1
    },
    'default_tags': {
        position: Number.POSITIVE_INFINITY
    },
    'custom_paragraph': {
        miniParaMaxChar: MINI_PARA_MAX_CHAR
    }
});

export { TICKET_DETAILS_FIELD_CONFIG }
