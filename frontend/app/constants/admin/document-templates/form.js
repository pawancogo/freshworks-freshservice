import { getEnvValue } from 'freshservice/utils/common';

const DESCRIPTION_MAX_CHARACTERS_LENGTH = 650;
const EXTRACT_DOCUMENT_PLACEHOLDER_URL = 'admin/document_templates/extract-placeholders';
const MAX_PLACEHOLDERS_LIMIT = 200;
const EXTRACT_DOCUMENT_PDF_URL = 'admin/document_templates/preview';
const PDF_PREVIEW_PROGRESS_URL = 'admin/document_templates/preview_progress?attachment_id={attachmentId}';
const PDF_URL_POLLING_INTERVAL = getEnvValue({ prod: 3000, test: 100 });
const PDF_URL_MAX_RETRIES = getEnvValue({ prod: 20, test: 3 });
const PLACEHOLDER_INVALID_CHARACTERS = 'invalid_characters';
const PLACEHOLDER_CHARACTERS_LIMIT_EXCEEDED = 'placeholder_character_limit_exceeded';
const PLACEHOLDER_ERROR_CODES = [PLACEHOLDER_INVALID_CHARACTERS, PLACEHOLDER_CHARACTERS_LIMIT_EXCEEDED];
const ALL_PLACEHOLDER_ERROR = 'all';
const SPECIAL_PLACEHOLDER_ERROR = 'special';
const LIMIT_PLACEHOLDER_ERROR = 'limit';
const PLACEHOLDER_ERROR_CONFIG = {
	[ALL_PLACEHOLDER_ERROR]: {
		codes: PLACEHOLDER_ERROR_CODES,
		errorKey: 'fs.module_admin.document_templates.placeholder_consolidated_error',
		errorDescKey: 'fs.module_admin.document_templates.placeholder_consolidated_error_desc'
	},
	[SPECIAL_PLACEHOLDER_ERROR]: {
		codes: [PLACEHOLDER_INVALID_CHARACTERS],
		errorKey: 'fs.module_admin.document_templates.placeholder_invalid_char_error',
		errorDescKey: 'fs.module_admin.document_templates.placeholder_consolidated_error_desc'
	},
	[LIMIT_PLACEHOLDER_ERROR]: {
		codes: [PLACEHOLDER_CHARACTERS_LIMIT_EXCEEDED],
		errorKey: 'fs.module_admin.document_templates.placeholder_char_limit_error',
		singleErrorKey: 'fs.module_admin.document_templates.placeholder_char_limit_single_error',
		errorDescKey: 'fs.module_admin.document_templates.placeholder_char_limit_error_desc'
	}
};
const ACCEPTED_FILE_TYPES = ['.docx'];
const SEARCH_PLACEHOLDERS_LIMIT = 5;

const PLACEHOLDER_DATA_TYPES = {
	TEXT: 'text',
	PARAGRAPH: 'paragraph',
	DATE: 'date_time',
	NUMBER: 'number',
	DECIMAL: 'decimal',
	CHECKBOX: 'checkbox',
	DROPDOWN: 'dropdown'
};

const DEFAULT_FIELD_TYPE = PLACEHOLDER_DATA_TYPES.TEXT;

const getTableConfig = (intl) => {
	return [
		{
			name: 'label',
			valuePath: 'label',
			label: intl.t('fs.common.placeholder.title'),
			position: 1,
			isResizable: false,
			isSortable: false,
			width: 92,
			cellComponent: 'admin/document-templates/form/placeholder-list/cell-components/placeholder-name-cell'
		},
		{
			name: 'type',
			valuePath: 'type',
			label: intl.t('fs.common.data_type'),
			position: 2,
			isResizable: false,
			isSortable: false,
			width: 126,
			cellComponent: 'admin/document-templates/form/placeholder-list/cell-components/data-type-cell'
		},
		{
			name: 'required',
			valuePath: 'required',
			label: intl.t('fs.common.mandatory'),
			position: 3,
			isResizable: false,
			isSortable: false,
			width: 68,
			cellComponent: 'admin/document-templates/form/placeholder-list/cell-components/mandatory-cell'
		},
	];
};


const placeholderDataTypeOptions = (intl) => [
	{
		value: PLACEHOLDER_DATA_TYPES.TEXT,
		name: intl.t('fs.form.data_type.single_line_text'),
		iconUrl: 'text-icon'
	},
	{
		value: PLACEHOLDER_DATA_TYPES.PARAGRAPH,
		name: intl.t('fs.form.data_type.paragraph'),
		iconUrl: 'paragraph-icon'
	},
	{
		value: PLACEHOLDER_DATA_TYPES.DATE,
		name: intl.t('fs.form.data_type.date'),
		iconUrl: 'date-icon'
	},
	{
		value: PLACEHOLDER_DATA_TYPES.NUMBER,
		name: intl.t('fs.form.data_type.numeric'),
		iconUrl: 'number-icon'
	},
	{
		value: PLACEHOLDER_DATA_TYPES.DECIMAL,
		name: intl.t('fs.form.data_type.decimal'),
		iconUrl: 'decimal-icon'
	},
	{
		value: PLACEHOLDER_DATA_TYPES.DROPDOWN,
		name: intl.t('fs.form.data_type.dropdown'),
		iconUrl: 'dropdown-icon'
	},
	{
		value: PLACEHOLDER_DATA_TYPES.CHECKBOX,
		name: intl.t('fs.form.data_type.checkbox'),
		iconUrl: 'checkbox-icon'
	}
];

export {
	DESCRIPTION_MAX_CHARACTERS_LENGTH,
	EXTRACT_DOCUMENT_PLACEHOLDER_URL,
	MAX_PLACEHOLDERS_LIMIT,
	EXTRACT_DOCUMENT_PDF_URL,
	PDF_PREVIEW_PROGRESS_URL,
	PDF_URL_POLLING_INTERVAL,
	PDF_URL_MAX_RETRIES,
	PLACEHOLDER_ERROR_CODES,
	PLACEHOLDER_ERROR_CONFIG,
	PLACEHOLDER_INVALID_CHARACTERS,
	PLACEHOLDER_CHARACTERS_LIMIT_EXCEEDED,
	ALL_PLACEHOLDER_ERROR,
	SPECIAL_PLACEHOLDER_ERROR,
	LIMIT_PLACEHOLDER_ERROR,
	ACCEPTED_FILE_TYPES,
	SEARCH_PLACEHOLDERS_LIMIT,
	getTableConfig,
	placeholderDataTypeOptions,
	PLACEHOLDER_DATA_TYPES,
	DEFAULT_FIELD_TYPE
}