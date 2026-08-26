import { FROALA_TOOLBAR_OPTIONS_DEFAULT } from 'freshservice/constants/froala-editor/default';
import {DETAIL_PAGE_FROALA_EDITOR_IDS} from 'freshservice/constants/tickets/details';
import { getEnvValue } from 'freshservice/utils/common';

// Config specific to task form description froala
const FROALA_TOOLBAR_TASKS_OPTIONS = {
	fieldOptions: {
		...FROALA_TOOLBAR_OPTIONS_DEFAULT.fieldOptions,
		...{
            useDivOnEnter: true, // custom flag, used in froala-extended component
            skipEmptyBR: true,
            id: DETAIL_PAGE_FROALA_EDITOR_IDS["TASK"],
			placeholderText: '',
            height: 140,
            toolbarButtons: [
                'bold', 'strikeThrough', 'italic',
                'underline', 'formatOL', 'formatUL', 'textColor', 'backgroundColor',
                'insertLink', 'insertImage', 'clearFormatting'
            ],
            renderInPlace: true,
            charCounterMax: 65530,
            charCounterCount: false,
            hasCustomEvents: true,
            customEventsArray: [
                { event: 'wrapFont', callback: null }
			],
		}
	}
};
const DEFAULT_FIELDS_PROPERTY = {
	group_id: {
        iconUrl: 'group',
        value: 'currentModalTask.group.name',
        iconClass: 'group-icon',
	},
	owner_id: {
        iconUrl: 'personal',
        value: 'currentModalTask.agent.name',
        iconClass: 'agent-icon',
	},
	status: {
        iconUrl: 'checkmark-circle',
        value: 'getStatusValue',
        iconClass: 'status-icon',
	},
	notify_before: {
        iconUrl: 'mail-box',
        value: 'getNotifyBeforeTime',
        iconClass: 'notify-icon',
	},
	due_date: {
        iconUrl: 'calendar-black',
        value: 'currentModalTask.dueDate',
        iconClass: 'date-icon',
	}
};

const PROJECT_DEFAULT_FIELDS_PROPERTY = [
    {
        name: "status",
        label: "fs.common.status",
        iconUrl: 'checkmark-circle',
        value: 'model.status_name',
        iconClass: 'status-icon',
	},
    {   
        name: "assing-to",
        label: "fs.common.assign_to",
        iconUrl: 'personal',
        value: 'model.agent.name',
        iconClass: 'agent-icon'
    },
    {
        name: "planned-start-date",
        label: "fs.workload.sort_options.planned_start_date",
        iconUrl: 'task-custom',
        value: 'model.planned_start_date',
        iconClass: 'custom-icon',
        domType: 'date'
    },
    {
        name: "planned-end-date",
        label: "fs.workload.sort_options.planned_end_date",
        iconUrl: 'task-custom',
        value: 'model.planned_end_date',
        iconClass: 'custom-icon',
        domType: 'date'
    }

]

const PLANNED_FIELDS_PROPERTY = {
    planned_start_date: {
        iconUrl: 'calendar-black',
        value: 'currentModalTask.plannedStartDate',
        iconClass: 'date-icon'
    },
    planned_end_date: {
        iconUrl: 'calendar-black',
        value: 'currentModalTask.plannedEndDate',
        iconClass: 'date-icon'
    },
    planned_effort: {
        iconUrl: 'recent',
        value: 'currentModalTask.plannedEffort',
        iconClass: 'status-icon'
    }
}

const WORKSPACE_FIELDS_PROPERTY = {
    workspace_id: {
        iconUrl: 'ws-field-icon',
        value: 'currentModalTask.workspace.name',
        iconClass: 'ws-field-icon'
    }
}

const NEW_TASK_FORM_FIELDS = {
    workspace_id: {
        allowNull: false,
        optionLabelPath: "name",
        defaultField: true,
        fieldOptions: {
            optionsComponent: "ui-components/dropdown/workspace/select-option",
            selectedItemComponent: "ui-components/dropdown/workspace/selected-option"
        }
    },
    description: {
        fieldOptions: FROALA_TOOLBAR_TASKS_OPTIONS.fieldOptions
    },
    owner_id: {
        allowNull: true,
        optionLabelPath: "displayName",
        optionValuePath: "id",
    },
    group_id: {
        allowNull: true,
        optionLabelPath: "name",
        optionValuePath: "id",
    },
    due_date: {
        fieldOptions: {
            allowClear: false
        }
    },
    notify_before: {
        optionValuePath: "_id",
    },
    status: {
        optionValuePath: "_id",
    },
    dropdown: {
        optionValuePath: "_id",
        fieldOptions: {
            allowClear: true
        },
        placeholder: 'fs.common.select'
    },
    planned_effort: {
        placeholder: 'fs.common.effort_placeholder'
    }
};

const FORMULA_DEFAULT_FIELD_NAME_MAP = {
    'ownerId': 'owner_id',
    'groupId': 'group_id',
    'notifyBefore': 'notify_before',
    'dueDate': 'due_date',
    'plannedStartDate': 'planned_start_date',
    'plannedEndDate': 'planned_end_date',
    'plannedEffort': 'planned_effort',
    'workspaceId': 'workspace_id'
}

function getFieldNameFromProperty(propertyName) {
    const fieldName = propertyName.includes('.') ? propertyName.split('.').pop() : propertyName;
    //For default fields, we map the property name to the field name, while for custom fields, we can use the property name directly.
    return FORMULA_DEFAULT_FIELD_NAME_MAP[fieldName] || fieldName;
}

const MODULE = "tickets"

const TASK_ACTIONS = {
    ADD: "add",
    EDIT: "edit",
    SHOW: "show",
    DELETE: "delete"
}

const TASKABLE_CONFIGS = {
    '5': {
        name: 'ticket',
        privilege: 'manage_tickets'
    },
    '7': {
        name: 'problem',
        privilege: 'view_problems'
    },
    '6': {
        name: 'change',
        privilege: 'view_changes'
    },
    '8': {
        name: 'release',
        privilege: 'view_releases'
    },
    '101': {
        name: 'project',
        privilege: 'view_projects'
    }
}


// having a higher timeout in test suite will cause random failure, so reducing the timeout using env
const RESTORE_TIMEOUT = getEnvValue({ prod: 30 * 1000, test: 500 });
const DELETE_DEBOUNCE = 500;
const DUEDATE_FORM_FORMAT = 'dateAsNumbersWithDashWithoutTime';

//  As part of the task sequencing feature, a soft limit of 100 tasks per parent entity will be introduced.
const MAXIMUM_TASKS_ALLOWED = 100;

const STACK_RANK_LIMITS = {
    MINIMUM: 1,
    //  Stack rank will never exceed the total number of tasks
    MAXIMUM: MAXIMUM_TASKS_ALLOWED
}

const TASKS = {
    TASKS_PER_PAGE: 30,
    DEFAULT_PAGE: 1,
    FILTERS_TEXT: {
        DEFAULT_FILTER_STATUS: 'fs.common.modules.tasks.unresolved',
        CLOSED_FILTER_STATUS: 'fs.common.modules.tasks.closed'
    },
    FILTERS_OPTION: {
        DEFAULT_FILTER_STATUS: 'unresolved',
        CLOSED_FILTER_STATUS: 'closed'
    },
    // The "All tasks" filter is added as part of Task Sequencing feature and "Closed" is shown as "Completed"
    TASK_SEQUENCING_FILTERS: {
        TEXT: {
            ALL_FILTER_STATUS: 'fs.common.modules.tasks.all',
            CLOSED_FILTER_STATUS: 'fs.common.modules.tasks.completed',
        },
        OPTION: {
            ALL_FILTER_STATUS: 'all',
            CLOSED_FILTER_STATUS: 'closed',
        }
    },
    GET_FILTER_BY_STATUS: {
        "1": 'open_or_inprogress',
        "2": 'open_or_inprogress',
        "3": 'closed'
    },
    TASK_STATUS : {
        OPEN: 1,
        INPROGRESS: 2,
        CLOSED: 3,
        BLOCKED: 4
    },
    TPCR_TASK_STATUS: {
        OPEN: 1,
        INPROGRESS: 2,
        CLOSED: 3,
        BLOCKED: 4
    },
    //In flag cleanup this needs to be removed
    FLAG_BASED_STATUS_OPTION:{
        'open_or_inprogress' : 'unresolved',
        'unresolved' : 'unresolved',
        'closed': 'closed'
    }
}

const TRANSFORM_DELETE_CLASS = 'transform-delete';

const TASK_DEPENDENCY_TYPE = {
    DEFAULT: 0,
    FINISH_TO_START: 1
}

const TASK_TYPE_MAPPING = {
	'Itil::Change': 'changes',
	'Helpdesk::Ticket': 'tickets',
	'Itil::Problem': 'problems',
	'Itil::Release': 'releases'
}

// used by task adapter
const API_TASK_TYPE_MAPPING = {
    'Itil::Change': 'change',
    'Helpdesk::Ticket': 'ticket',
    'Itil::Problem': 'problem',
    'Itil::Release': 'release'
}

export function getNoAgentMsg(intl) {
    return {
        id: null,
        displayName: intl.t("fs.common.no_agent_in_group"),
        disabled: true
    }
}

export function getStatusOptions(intl) {
    return [
        {
            name: intl.t("fs.common.modules.tasks.status_1"),
            id: "1"
        },
        {
            name: intl.t("fs.common.modules.tasks.status_2"),
            id: "2"
        },
        {
            name: intl.t("fs.common.modules.tasks.status_3"),
            id: "3"
        }
    ];
}

export function getNotifyBeforeValue(value, intl) {
    const notifyObj = {
        '0': intl.t('fs.common.modules.tasks.notify.never'),
        '900': intl.t('fs.common.modules.tasks.notify.fifteen'),
        '1800': intl.t('fs.common.modules.tasks.notify.thirty'),
        '2700': intl.t('fs.common.modules.tasks.notify.forty_five'),
        '3600': intl.t('fs.common.modules.tasks.notify.one_hour'),
        '7200': intl.t('fs.common.modules.tasks.notify.two_hour')
    }
    return notifyObj[value];
}

export {
    TASKS,
    DUEDATE_FORM_FORMAT,
    TRANSFORM_DELETE_CLASS,
    RESTORE_TIMEOUT,
    DELETE_DEBOUNCE,
    TASK_ACTIONS,
    MODULE,
    TASK_TYPE_MAPPING,
    API_TASK_TYPE_MAPPING,
    NEW_TASK_FORM_FIELDS,
    DEFAULT_FIELDS_PROPERTY,
    WORKSPACE_FIELDS_PROPERTY,
    PLANNED_FIELDS_PROPERTY,
    TASKABLE_CONFIGS,
    PROJECT_DEFAULT_FIELDS_PROPERTY,
    MAXIMUM_TASKS_ALLOWED,
    TASK_DEPENDENCY_TYPE,
    STACK_RANK_LIMITS,
    getFieldNameFromProperty
};
