export const FIELD_MAP = {
    basic: [
        {
            label: 'fs.common.email',
            valueKey: 'primaryEmail',
        },
        {
            label: 'fs.clients.details.cards.fields.phone_number',
            valueKey: 'mobilePhoneNumber',
        },
        {
            label: 'fs.modules.Location',
            valueKey: 'locationName',
        }
    ],
    default: [
        {
            label: 'fs.common.title',
            valueKey: 'jobTitle',
        },
        {
            label: 'fs.status_page.preview.timezone',
            valueKey: 'timeZone',
        },
        {
            label: 'fs.service_request.manage_translation.language',
            valueKey: 'language',
        },
        {
            label: 'fs.common.user_fields.work_phone',
            valueKey: 'workPhoneNumber',
        }
    ],
    additional: [
        {
            label: 'fs.clients.contact.vip_user',
            valueKey: 'vipUser',
						key: 'vip_user'
				},
        {
            label: 'fs.clients.contact.background_information',
            valueKey: 'description',
						key: 'description'
        },
        {
            label: 'fs.modules.Department',
            valueKey: 'departmentNames',
						key: "department"
        },
        {
            label: 'fs.clients.contact.secondary_emails',
            valueKey: 'secondaryEmails',
						key: 'secondary_emails',
						position: -Infinity // Always show this field first
        },
        {
            label: 'fs.common.reporting_manager',
            valueKey: 'reportingManager.name',
						key: 'reporting_manager'
        },
        {
            label: 'fs.clients.contact.time_format',
            valueKey: 'timeFormat',
						key: 'time_format'
        },
        {
            label: 'fs.clients.contact.address',
            valueKey: 'address',
						key: 'address'
        },
        {
            label: 'fs.clients.contact.can_see_all_tickets_from_this_client',
            valueKey: 'canSeeAllTicketsFromAssociatedWorkspaces',
						key: "ticket_workspace_head"
        },
        {
            label: 'fs.common.groups',
            valueKey: 'contactGroupNames',
						key: 'contact_groups',
						position: Infinity // Always show this field last
        },
        {
            label: 'fs.clients.contact.can_see_all_tickets_from_this_department',
            valueKey: 'canSeeAllTicketsFromAssociatedDepartments',
						key: "department_head"
        }
    ]
};

export const TIME_FORMATS = [
    { id: '12h', value: '12-hour' },
    { id: '24h', value: '24-hour' },
];

export const ERROR_CODES = {
    CONTACTS_WITH_TICKETS_REASSIGN_NOT_ALLOWED: 'contacts_with_tickets_reassign_not_allowed',
		MERGE_EMAIL_LIMIT_EXCEEDED: 'email_limit',
}

export const CONTACT_IMAGE_MAX_SIZE_IN_MB = 5;
export const MAX_CONTACTS_TO_MERGE = 5;

export default {
    FIELD_MAP,
    TIME_FORMATS,
    ERROR_CODES,
    CONTACT_IMAGE_MAX_SIZE_IN_MB
};
