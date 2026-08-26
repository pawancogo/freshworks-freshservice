import { FROALA_TOOLBAR_OPTIONS_DEFAULT } from 'freshservice/constants/froala-editor/default';

const SERVICE_CREATE_FORM = (intl) => {
	return {
		name: 'create-service-form',
		formOptions: { class: 'ember-form', reApplyValidations: true },
		fields: [{
			name: "name",
			placeholder: intl.t('fs.services.create_form.name_placeholder'),
			label: intl.t('fs.services.create_form.name_placeholder'),
			autocomplete: 'off',
		}, {
			name: 'health',
			choices: [],
			label: intl.t('fs.services.list.status'),
			disableCamelize: true,
			required: true,
			fieldOptions: {
				allowClear: false
			}
		},{
			name: 'description',
			autocomplete: 'off',
			fieldOptions: {
				richText: true,
				...FROALA_TOOLBAR_OPTIONS_DEFAULT.fieldOptions,
				placeholderText: intl.t('fs.form.froala.description_textarea_placeholder')
			}
		}, {
			name: 'impact',
			required: false,
			fieldOptions: {
				allowClear: false
			}
		}, {
			name: 'workspaceId',
			label: intl.t('fs.common.workspace'),
			choices: [],
			required: true,
			fieldOptions: {
				allowClear: true,
				optionsComponent: 'ui-components/dropdown/workspace/select-option',
				selectedItemComponent: 'ui-components/dropdown/workspace/selected-option'
			}
		}, {
			name: 'assetTypeId',
			label: intl.t('fs.services.service_type'),
			required: true,
			fieldOptions: {
				allowClear: false
			}
		}, {
			name: 'groupId',
			label: intl.t('fs.services.list.managed_by_grp'),
			hint: intl.t('fs.services.create_form.managed_by_group_hint'),
			fieldOptions: {
				allowClear: true
			}
		}, {
			name: 'agentId',
			label: intl.t('fs.services.list.managed_by'),
			choices: [],
			hint: intl.t('fs.services.create_form.managed_by_hint'),
			fieldOptions: {
				allowClear: true,
				optionsComponent: 'module-ams/services/create/form/avatar-options',
				selectedItemComponent: 'module-ams/services/create/form/avatar-selected'
			}
		}, {
			name: 'departmentId',
			fieldOptions: {
				allowClear: true,
				multiple: false
			}
		}, {
			name: 'userId',
			fieldOptions: {
				allowClear: true
			}
		}, {
			name: 'assignedOn',
			removeDefaultPrefixForCustomFields: false,
			appendPrefixForCustomFields: false,
		}, {
			name: 'endOfLife',
			removeDefaultPrefixForCustomFields: false,
			appendPrefixForCustomFields: false,
		}],
		fieldNameToHintComponentMap: {
			groupId: 'ui-components/form-fields/form-hint',
			agentId: 'ui-components/form-fields/form-hint',
		}
	}
}

const SERVICE_CREATE_FIELDS_MAP = {
	name: 'text-field',
	health: 'power-select-field',
	description: 'textarea-field',
	workspaceId: 'power-select-field',
	assetTypeId: 'power-select-field',
	impact: 'power-select-field',
	groupId: 'power-select-field',
	agentId: 'power-select-field'
}

const ASSET_DEFAULT_FIELDS_MAP = {
	assetTag: 'text-field',
	locationId: 'power-select-field',
	departmentId: 'auto-complete',
	userId: 'auto-complete',
	assignedOn: 'date-time-field',
	endOfLife: 'date-field'
}

const SERVICE_CUSTOM_FIELD_TYPE_MAP = {
	text: 'text-field',
	date: 'date-time-field',
	bigint: 'number-field',
	number: 'number-field',
	checkbox: 'checkbox-field',
	paragraph: 'textarea-field',
	dropdown: 'power-select-field',
	nested_field: 'power-select-dependent-field',
	custom_content: 'static-rich-text-field',
	auto_complete: 'auto-complete',
};

const SERVICE_CUSTOM_TITLE_FIELD = ((name) => {
	return {
		name,
		field_type: "custom_content",
		content: `&lt;h3 class=section-title&gt;${name}&lt;/h3&gt;`,
		disableCamelize: true,
		fieldClasses: `section-title-${name}`,
		displayedToAgents: true
	}
});

const REQUESTER_SEARCH_URL = {
		ALL: '/search/autocomplete/requesters',
		WITH_DEPT: '/search/autocomplete/requesters?dept_id={deptId}'
}

const SERVICE_IMPACT_DEFAULT_VALUE = 'low';

const SERVICE_HEALTH_DEFAULT_VALUE = 'Operational';

export {
	SERVICE_CREATE_FORM,
	ASSET_DEFAULT_FIELDS_MAP,
	SERVICE_CREATE_FIELDS_MAP,
	SERVICE_CUSTOM_TITLE_FIELD,
	SERVICE_CUSTOM_FIELD_TYPE_MAP,
	SERVICE_IMPACT_DEFAULT_VALUE,
	SERVICE_HEALTH_DEFAULT_VALUE,
	REQUESTER_SEARCH_URL
}