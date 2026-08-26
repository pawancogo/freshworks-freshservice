import { FROALA_TOOLBAR_OPTIONS_DEFAULT } from 'freshservice/constants/froala-editor/default';
import {DETAIL_PAGE_FROALA_EDITOR_IDS} from 'freshservice/constants/tickets/details';

import { validator } from 'ember-cp-validations';
import ENV from 'freshservice/config/environment';

const APPROVAL_TYPES = [
    ['everyone',        1, 'fs.common.approval.already_rejected', 'approval-rejected', 'fs.common.approval.group_types.everyone' ],
    ['anyone',          2, 'fs.common.approval.already_approved', 'approval-accepted', 'fs.common.approval.group_types.anyone' ],
    ['majority',        3, {
                            1: 'fs.common.approval.approved_by_majority',
                            2: 'fs.common.approval.rejected_by_majority' }, '', 'fs.common.approval.group_types.majority' ],
    ['first_responder', 4, {
                            1: 'fs.common.approval.already_approved',
                            2: 'fs.common.approval.already_rejected',}, '', 'fs.common.approval.group_types.first_responder' ]
];


// { 1: 'fs.common.approval.group_types.everyone', ... }
const APPROVAL_GROUP_SVG_TYPE_BY_ID = APPROVAL_TYPES.reduce((acc, arr) => {
    acc[arr[1]] = arr[4];
    return acc;
}, {});

// { 1: 'everyone', ...  }
const APPROVAL_TYPE_BY_ID = APPROVAL_TYPES.reduce((acc, arr) => {
    acc[arr[1]] = arr[0];
    return acc;
}, {});

// { 1: 'fs.common.approval.already_rejected', ...  }
const APPROVAL_TRANS_TYPE_BY_ID = APPROVAL_TYPES.reduce((acc, arr) => {
    acc[arr[1]] = arr[2];
    return acc;
}, {});

// { 'everyone': 1, ...  }
const APPROVAL_ID_BY_TYPE = APPROVAL_TYPES.reduce((acc, arr) => {
    acc[arr[0]] = arr[1];
    return acc;
}, {});

const APPROVALS_STATUSES = [
    ['requested',        0,  'Requested',     'approval-requested',    'fs.common.approval.status.requested' ],
    ['approved',         1,  'Approved',      'approval-accepted',     'fs.common.approval.status.approved'  ],
    ['rejected',         2,  'Rejected',      'approval-rejected',     'fs.common.approval.status.rejected'  ],
    ['cancelled',        3,  'Cancelled',     'approval-cancelled',    'fs.common.approval.status.cancelled_default'],
    ['not_requested',    4,  'Not Requested', '',                      'fs.common.approval.status.not_requested'  ],
    ['peer_responded',   5,  'Peer Responded', {
                                    0: 'approval-already-rejected',
                                    1: 'approval-already-accepted' },  'fs.common.approval.status.peer_responded' ]
];

const APPROVED_REJECTED_STATUSES = ['approved', 'rejected'];

// { 1: 'approval-requested', ...  }
const APPROVAL_SVG_NAME_BY_ID = APPROVALS_STATUSES.reduce((acc, arr) => {
    acc[arr[1]] = arr[3];
    return acc;
}, {});

// { requested: 0, ...  }
const APPROVAL_ID_BY_KEY = APPROVALS_STATUSES.reduce((acc, arr) => {
    acc[arr[0]] = arr[1];
    return acc;
}, {});

// { 0: requested, ...  }
const APPROVAL_KEY_BY_ID = APPROVALS_STATUSES.reduce((acc, arr) => {
    acc[arr[1]] = arr[0];
    return acc;
}, {});

// { 0: 'fs.common.approval.status.requested', ...  }
const APPROVAL_TRANS_PATH_BY_ID = APPROVALS_STATUSES.reduce((acc, arr) => {
    acc[arr[1]] = arr[4];
    return acc;
}, {});

// { requested: 'fs.common.approval.status.requested', ...  }
const APPROVAL_TRANS_PATH_BY_KEY = APPROVALS_STATUSES.reduce((acc, arr) => {
    acc[arr[0]] = arr[4];
    return acc;
}, {});

// [{ id: '0', name: 'requested' }]
const APPROVAL_STATUS_AS_ID_NAME = APPROVALS_STATUSES.reduce((acc, arr) => {
    acc.push({ id: arr[1], name: arr[0] });
    return acc;
}, []);

const REQUESTER_URL = ENV.environment === 'development' ? `${ENV.APP.hostURL}/api/_/search/autocomplete/requesters` : `/api/_/search/autocomplete/requesters`;

// Form constants

const APPROVAL_TYPES_ARRAY = [
    {
        id: '1',
        name: 'everyone',
        value: 'fs.common.approval.types.everyone'
    },
    {
        id: '2',
        name: 'anyone',
        value: 'fs.common.approval.types.anyone'
    },
    {
        id: '3',
        name: 'majority',
        value: 'fs.common.approval.types.majority'
    },
    {
        id: '4',
        name: 'first_responder',
        value: 'fs.common.approval.config.first_responder'
    },
];

const APPROVAL_CHAIN_TYPES_ARRAY = [
    {
        id: 1,
        value: 'fs.common.approval.approval_chain_rules.everyone'
    },
    {
        id: 2,
        value: 'fs.common.approval.approval_chain_rules.anyone'
    },
    {
        id: 3,
        value: 'fs.common.approval.approval_chain_rules.majority'
    },
    {
        id: 4,
        value: 'fs.common.approval.approval_chain_rules.first_responder'
    },
];

const CHAIN_STATUS_MESSAGES = {
    approved: {
        1: "fs.common.approval.chain_status_message.approved.everyone",
        2: "fs.common.approval.chain_status_message.approved.anyone",
        3: "fs.common.approval.chain_status_message.approved.majority",
        4: "fs.common.approval.chain_status_message.approved.first_responder",
    },
    rejected: {
        1: "fs.common.approval.chain_status_message.rejected.everyone",
        2: "fs.common.approval.chain_status_message.rejected.anyone",
        3: "fs.common.approval.chain_status_message.rejected.majority",
        4: "fs.common.approval.chain_status_message.rejected.first_responder",
    },
    // If the chain is canceled, regardless of the approval type, we show the same message.
    cancelled: "fs.common.approval.chain_status_message.cancelled",
    // Special case: draft PIR with cancelled approvalStatus, but chain not cancelled.
    pir_cancelled_due_to_group_cancellations_or_report_edits: "fs.common.approval.chain_status_message.pir_cancelled_due_to_group_cancellations_or_report_edits",
};

const GROUP_STATUS_MESSAGES = {
    approved: "fs.common.approval.group_status_message.approved",
    rejected: "fs.common.approval.group_status_message.rejected",
    cancelled: "fs.common.approval.group_status_message.cancelled",
    already_approved: {
        2: "fs.common.approval.group_status_message.already_approved.group", // anyone
        3: "fs.common.approval.group_status_message.already_approved.majority", // majority
        4: "fs.common.approval.group_status_message.already_approved.group", // first_responder
    },
    already_rejected: {
        1: "fs.common.approval.group_status_message.already_rejected.group", // everyone
        3: "fs.common.approval.group_status_message.already_rejected.majority", // majority
        4: "fs.common.approval.group_status_message.already_rejected.group", // first_responder
    },
};

const PEER_APPROVAL_STATUS_MESSAGES = {
    approved: {
        2: "fs.common.approval.peer_approval_status_message.approved.person", // anyone
        3: "fs.common.approval.peer_approval_status_message.approved.majority", // majority
        4: "fs.common.approval.peer_approval_status_message.approved.person", // first_responder
    },
    rejected: {
        1: "fs.common.approval.peer_approval_status_message.rejected.person", // everyone
        3: "fs.common.approval.peer_approval_status_message.rejected.majority", // majority
        4: "fs.common.approval.peer_approval_status_message.rejected.person", // first_responder
    }
};

const SYSTEM_PEER_APPROVAL_STATUS_MESSAGES = {
    approved: "fs.common.approval.peer_approval_status_message.approved.system",
    rejected: "fs.common.approval.peer_approval_status_message.rejected.system"
};

const N0_MEMBERS_GROUP_WARNING = {
    agentGroups: 'fs.common.approval.no_approvers_group',
    requesterGroups: 'fs.common.approval.no_approvers_group',
    cab: 'fs.common.approval.no_approvers_cab',
};

// Config specific to form description froala
const FROALA_TOOLBAR_OPTIONS = {
    fieldOptions: {
        ...FROALA_TOOLBAR_OPTIONS_DEFAULT.fieldOptions,
        ...{
            useDivOnEnter: true, // custom flag, used in froala-extended component
            skipEmptyBR: true,
            id: DETAIL_PAGE_FROALA_EDITOR_IDS["APPROVAL"],
            height: 355,
            placeholderText: '',
            toolbarButtons: [
                'bold', 'strikeThrough', 'italic', 'underline',
                'align', 'formatOL', 'formatUL', 'outdent',
                'indent', 'insertLink'
            ],
            renderInPlace: true,
            hasCustomEvents: true,
            customEventsArray: [
                { event: 'wrapFont', callback: null }
            ],
        }
    }
};

const APPROVALS_FORM = {
    name: 'approval-new-form',
    formOptions: { class: 'ember-form' },
    fields: [
        {
            name: 'approvers',
            inputType: 'auto-complete',
            link: '',
            searchEnabled: true,
            optionValuePath: '',
            optionLabelPath: 'details',
            optionTargetPath: 'results',
            required: true,
            editable: true,
            renderInPlace: true,
            fieldOptions: {
                multiple: true,
                creatable: false,
                optionsComponent: 'ui-components/dropdown/requester-autocomplete'
            },
            label: "fs.common.recipient_to",
            placeholder: "fs.form.dropdown.select"
        },
        {
            name: 'approvalType',
            inputType: 'power-select-field',
            optionValuePath: 'id',
            optionLabelPath: 'value',
            required: false,
            editable: true,
            renderInPlace: true,
            label: "fs.common.approval.type",
            placeholder: "fs.form.dropdown.select",
            getChoices: APPROVAL_TYPES_ARRAY,
        },
        {
            name: 'emailContent',
            inputType: 'textarea-field',
            editable: true,
            required: true,
            label: 'fs.form.label_for_description',
            fieldOptions: FROALA_TOOLBAR_OPTIONS.fieldOptions
        }
    ]
};

const APPROVAL_GROUP_FORM = {
    name: 'approval-new-group-form',
    formOptions: { class: 'ember-form' },
    fields: [
        {
            name: 'approvalGroupName',
            label: 'fs.common.approval.name_group',
            inputType: 'text-field',
            placeholder: 'fs.common.approval.name_group_placeholder',
            editable: true,
            required: false
        },
        {
            name: 'approvalType',
            inputType: 'power-select-field',
            optionValuePath: 'id',
            optionLabelPath: 'value',
            required: false,
            editable: true,
            renderInPlace: true,
            label: 'fs.common.approval.type',
            placeholder: 'fs.form.dropdown.select',
            getChoices: APPROVAL_TYPES_ARRAY,
        },
        {
            name: 'emailContent',
            inputType: 'textarea-field',
            editable: true,
            required: false,
            label: 'fs.form.label_for_description',
            fieldOptions: FROALA_TOOLBAR_OPTIONS.fieldOptions
        }
    ]
};

const CREATE_FORM_FIELD_VALIDATORS = {
    'emailContent': {
        validators: [
            validator('presence', {
                presence: true,
                ignoreBlank: false,
                messageKey: 'fs.validation.field_required'
            }),
            validator('length', {
                min: 0,
                max: 65530
            })
        ]
    },
    'approvers': {
        validators: [
            validator('presence', {
                presence: true,
                ignoreBlank: false,
                messageKey: 'fs.validation.field_required'
            })
        ]
    },
    'approvalType': {
        validators: [
            validator('presence', {
                presence: true,
                ignoreBlank: false,
                messageKey: 'fs.validation.field_required'
            }),
            validator('number', {
                allowString: false,
                gte: 0,
                lte: 5,
            })
        ]
    }
};

const CREATE_GROUP_FORM_FIELD_VALIDATORS = {
    ...CREATE_FORM_FIELD_VALIDATORS,
    'approvalType': {
        validators: [
            validator('presence', {
                presence: true,
                ignoreBlank: false,
                messageKey: 'fs.validation.field_required'
            }),
            validator('number', {
                allowString: false,
                gte: 0,
                lte: 5,
                messageKey: 'fs.validation.field_required'
            })
        ]
    },
    'approvalGroupName': {
        validators: [
            validator('presence', {
                presence: true,
                ignoreBlank: true,
                messageKey: 'fs.validation.field_required'
            }),
            validator('length', { max: 100 }),
        ]
    }
};

const CREATE_GROUP_FORM_ERROR_MESSAGES = {
    name: 'fs.common.approval.same_group_name',
    status: 'fs.common.approval.approval_processed',
};

const APPROVERS = 'approvers';
const APPROVAL_TYPE = 'approvalType';
const TOOLTIP_DELAY = 400;

const SELECT_APPROVERS_OPTION = {
    CAB: 'cab',
    USERS: 'users',
    OWNERS: 'owners',
    AGENT_GROUPS: 'agentGroups',
    REQUESTER_GROUPS: 'requesterGroups'
}
const GROUP_OPTIONS = ['agentGroups', 'requesterGroups'];

const MODULE_SELECT_APPROVERS = {
    change: [
        { label: 'fs.changes.approvals.cab', id: SELECT_APPROVERS_OPTION.CAB },
        { label: 'fs.common.Users', id: SELECT_APPROVERS_OPTION.USERS },
        { label: 'fs.dashboard.announcements.agent_groups', id: SELECT_APPROVERS_OPTION.AGENT_GROUPS },
        { label: 'fs.dashboard.announcements.requester_groups', id: SELECT_APPROVERS_OPTION.REQUESTER_GROUPS },
        { label: 'fs.changes.approvals.owner_impacted_services', id: SELECT_APPROVERS_OPTION.OWNERS }
    ],
    ticket: [
        { label: 'fs.common.Users', id: SELECT_APPROVERS_OPTION.USERS },
        { label: 'fs.dashboard.announcements.agent_groups', id: SELECT_APPROVERS_OPTION.AGENT_GROUPS },
        { label: 'fs.dashboard.announcements.requester_groups', id: SELECT_APPROVERS_OPTION.REQUESTER_GROUPS }
    ],
    'post-incident-report': [
		{ label: 'fs.common.Users', id: SELECT_APPROVERS_OPTION.USERS },
	],
}
const HIDE_APPROVAL_CONTENT = [
    'post-incident-report'
];

/*
    Params passed to API_URLS:
    first  -> module name e.g., tickets
    second -> module item's display id
    third  -> approvals's id (will be applicable for approvals member action)
*/
const API_URLS = {
    CANCEL: `{module}/{item_id}/approvals/{id}/cancel`,
    RESEND: `{module}/{item_id}/approvals/{id}/resend`,
    QUERY:  `{module}/{item_id}/approvals/query-approval`,
    GROUP_CREATE: `{moduleName}/{itemId}/approval-groups`,
    APPROVAL_CHAIN: `{moduleName}/{displayId}/approval-chains`,
    CHAIN_UPDATE: `{moduleName}/{displayId}/approval-chains/{id}`,
    GROUP_UPDATE: `{moduleName}/{itemId}/approval-groups/{groupId}`,
    CANCEL_GROUP: `{moduleName}/{displayId}/approval-groups/{approvalGroupId}/cancel`,
    TEMPLATE: 'approvals/approval_template',
    EMAIL_TEMPLATE: {
        ticket: `ws/{workspaceId}/email-templates/99?agent_notification=true&language={lang}&default_lang_fallback=true`,
        change: `ws/{workspaceId}/email-templates/313?agent_notification=true`,
        // This is the default email template for PIR, and its backend ID is always 104.
        "post-incident-report": `ws/{workspaceId}/email-templates/104?agent_notification=true&language={lang}`,
    },
    // remove CONTENT during approvals_writes_to_service flag cleanup
    CONTENT:  `{module}/{item_id}/approvals/{id}/approval-content`,
    NEW_CONTENT: `approvals-platform/approvals/{id}/approval-content`,
    CABS_FETCH_URL: 'cabs',
    CAB_MEMBERS_FETCH_URL: '{moduleName}/{changeId}/cab-members?cab_id={cabId}',
    OWNERS_FETCH_URL: '{moduleName}/{changeId}/service-owners',
    USERS_FETCH_URL: 'search/autocomplete/requesters',
    AGENT_GROUP_MEMBERS_FETCH_URL: '{moduleName}/{itemId}/groups/{groupId}/members?page={page}&per_page={perPage}',
    REQUESTER_GROUPS_FETCH_URL: 'requester_groups',
    REQUESTER_GROUP_MEMBERS_FETCH_URL: '{moduleName}/{itemId}/requester-groups/{requesterGroupId}/members?page={page}&per_page={perPage}'
};

export {
    APPROVAL_ID_BY_KEY,
    APPROVAL_KEY_BY_ID,
    APPROVAL_ID_BY_TYPE,
    APPROVAL_TYPE_BY_ID,
    APPROVAL_SVG_NAME_BY_ID,
    APPROVAL_TRANS_TYPE_BY_ID,
    APPROVAL_TRANS_PATH_BY_ID,
    APPROVAL_TRANS_PATH_BY_KEY,
    TOOLTIP_DELAY,
    APPROVALS_FORM,
    CREATE_FORM_FIELD_VALIDATORS,
    CREATE_GROUP_FORM_FIELD_VALIDATORS,
    CREATE_GROUP_FORM_ERROR_MESSAGES,
    APPROVERS,
    APPROVAL_TYPE,
    APPROVAL_TYPES_ARRAY,
    APPROVAL_CHAIN_TYPES_ARRAY,
    APPROVAL_GROUP_SVG_TYPE_BY_ID,
    APPROVAL_STATUS_AS_ID_NAME,
    API_URLS,
    REQUESTER_URL,
    SELECT_APPROVERS_OPTION,
    GROUP_OPTIONS,
    N0_MEMBERS_GROUP_WARNING,
    MODULE_SELECT_APPROVERS,
    APPROVAL_GROUP_FORM,
    APPROVED_REJECTED_STATUSES,
    CHAIN_STATUS_MESSAGES,
    GROUP_STATUS_MESSAGES,
    PEER_APPROVAL_STATUS_MESSAGES,
    SYSTEM_PEER_APPROVAL_STATUS_MESSAGES,
    HIDE_APPROVAL_CONTENT
};