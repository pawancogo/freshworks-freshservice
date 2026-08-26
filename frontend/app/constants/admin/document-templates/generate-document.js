const POLLING_INTERVAL = 1000;
const MAX_RETRIES = 8; // At max ~17secs
const DEFAULT = 'default';
const PENDING = 'pending';
const GENERATED = 'generated';
const SIGNATURE_AWAITING = 'signature_awaiting';
const COMPLETED = 'completed';
const SIGNATURE_CANCELLED = 'signature_cancelled';
const SIGNATURE_DECLINED = 'signature_declined';
const SIGNATURE_EXPIRED = 'signature_expired';
const SIGNATURE_INITIATION_FAILED = 'signature_initiation_failed';
const REJECTED = 'rejected';
const SIGNED = 'signed';
const AWAITING = 'awaiting_signature';
const DECLINED = 'declined';
const FAILED = 'failed';
const CANCELLED = 'cancelled';
const EXPIRED = 'expired';
const LIMIT_REACHED = 'e_signature_limit_reached';
const ESIGN_EMAIL_VALIDATION_FAILED = 'e_signature_email_validation_failed';
const USERS_PAGE_URL = '/users/';
const WARNING = 'warning';
const ERROR = 'error';
const SUCCESS = 'success';
const AWAITING_STATUS = 'awaiting';
const INDEX_PLACEHOLDER_VALUE = 0;
const INDEX_MANDATORY = 1;
const NUMERIC_VALIDATOR_TYPES = { number: 'number-text', decimal: 'decimal' };
const TEXT_FIELD_MAX_LENGTH = 350;

const getTableConfig = (intl) => {
	return [
		{
			label: intl.t('fs.module_admin.document_templates.signer'),
			width: '160px',
			cellComponent: 'module-tickets/details/generate-document/signature-status/table-cell/signer'
		},
		{
			label: intl.t('fs.common.status'),
			width: '84px',
			cellComponent: 'module-tickets/details/generate-document/signature-status/table-cell/status'
		},
		{
			label: intl.t('fs.tickets.tabs.activity'),
			cellComponent: 'module-tickets/details/generate-document/signature-status/table-cell/activity'
		}
	];
}

const REGENERATE_VALID_STATUSES = [SIGNATURE_AWAITING, SIGNATURE_CANCELLED, SIGNATURE_DECLINED, SIGNATURE_EXPIRED, COMPLETED, FAILED];
const MKP_ESIGN_VALID_STATUSES = [GENERATED, SIGNATURE_INITIATION_FAILED];

const SIGNATURE_STATUS_BADGE_MAPPING = {
	[WARNING]: [AWAITING_STATUS, PENDING, SIGNATURE_AWAITING, GENERATED, SIGNATURE_INITIATION_FAILED],
	[ERROR]: [FAILED, REJECTED, SIGNATURE_DECLINED, SIGNATURE_EXPIRED, SIGNATURE_CANCELLED]
};

const SIGNATURE_STATUS_TRANSLATIONS_MAPPING = {
	[GENERATED]: 'fs.module_admin.document_templates.signature_status.to_be_sent',
	[PENDING]: 'fs.module_admin.document_templates.signature_status.processing',
	[SIGNATURE_AWAITING]: 'fs.module_admin.document_templates.signature_status.awaiting',
	[COMPLETED]: 'fs.module_admin.document_templates.signature_status.completed',
	[SIGNATURE_CANCELLED]: 'fs.module_admin.document_templates.signature_status.cancelled',
	[SIGNATURE_DECLINED]: 'fs.module_admin.document_templates.signature_status.declined',
	[SIGNATURE_EXPIRED]: 'fs.module_admin.document_templates.signature_status.expired',
	[SIGNATURE_INITIATION_FAILED]: 'fs.module_admin.document_templates.signature_status.signature_initiation_failed'
};

const AUTHORIZATION_INVALID_TOKEN = 'AUTHORIZATION_INVALID_TOKEN';
const INVALID_EMAIL_ADDRESS_FOR_RECIPIENT = 'INVALID_EMAIL_ADDRESS_FOR_RECIPIENT';
const DUPLICATE_RECIPIENT_ROUTING_ORDER = 'DUPLICATE_RECIPIENT_ROUTING_ORDER';
const ENVELOPE_LIMIT_EXCEEDED = 'ENVELOPE_LIMIT_EXCEEDED';
const ACCOUNT_INACTIVE = 'ACCOUNT_INACTIVE';
const USER_LACKS_PERMISSIONS = 'USER_LACKS_PERMISSIONS';
const FEATURE_NOT_ENABLED_FOR_ACCOUNT = 'FEATURE_NOT_ENABLED_FOR_ACCOUNT';
const GENERIC_ERROR = 'generic_error';

const SIGNATURE_STATUS_INFO_TRANSLATIONS_MAPPING = {
	[AUTHORIZATION_INVALID_TOKEN]: 'fs.module_admin.document_templates.signature_status_info.authorization_invalid_token',
	[INVALID_EMAIL_ADDRESS_FOR_RECIPIENT]: 'fs.module_admin.document_templates.signature_status_info.invalid_email_address_for_recipient',
	[DUPLICATE_RECIPIENT_ROUTING_ORDER]: 'fs.module_admin.document_templates.signature_status_info.duplicate_recipient_routing_order',
	[ENVELOPE_LIMIT_EXCEEDED]: 'fs.module_admin.document_templates.signature_status_info.envelope_limit_exceeded',
	[ACCOUNT_INACTIVE]: 'fs.module_admin.document_templates.signature_status_info.account_inactive',
	[USER_LACKS_PERMISSIONS]: 'fs.module_admin.document_templates.send_for_esign_no_access',
	[FEATURE_NOT_ENABLED_FOR_ACCOUNT]: 'fs.module_admin.document_templates.esign_provider_disabled',
	[GENERIC_ERROR]: 'fs.module_admin.document_templates.signature_status_info.generic_error'
};

const PREVIEW_ERROR_KEYS = {
	another_generation_in_progress: 'fs.module_admin.document_templates.another_generation_in_progress',
	previous_signature_cancellation_failed: 'fs.module_admin.document_templates.previous_signature_cancellation_failed'
};

export {
	POLLING_INTERVAL,
	MAX_RETRIES,
	DEFAULT,
	PENDING,
	GENERATED,
	SIGNATURE_AWAITING,
	COMPLETED,
	SIGNATURE_CANCELLED,
	SIGNATURE_DECLINED,
	SIGNATURE_EXPIRED,
	SIGNATURE_INITIATION_FAILED,
	REJECTED,
	SIGNED,
	AWAITING,
	DECLINED,
	FAILED,
	LIMIT_REACHED,
	ESIGN_EMAIL_VALIDATION_FAILED,
	USERS_PAGE_URL,
	CANCELLED,
	EXPIRED,
	REGENERATE_VALID_STATUSES,
	MKP_ESIGN_VALID_STATUSES,
	WARNING,
	ERROR,
	SUCCESS,
	SIGNATURE_STATUS_BADGE_MAPPING,
	SIGNATURE_STATUS_TRANSLATIONS_MAPPING,
	SIGNATURE_STATUS_INFO_TRANSLATIONS_MAPPING,
	PREVIEW_ERROR_KEYS,
	INDEX_PLACEHOLDER_VALUE,
	INDEX_MANDATORY,
	NUMERIC_VALIDATOR_TYPES,
	TEXT_FIELD_MAX_LENGTH,
	getTableConfig
}
