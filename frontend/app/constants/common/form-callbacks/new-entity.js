import { DEFAULT_FIELD_CONFIG_FOR_ANY_TYPE, LOOKUP_DATA_SOURCE_MAP } from 'freshservice/constants/common/form-field-configs/default';
import { UPDATE_COMMON_FIELD_CONFIG_PROPS, requesterFieldSearchUrl } from 'freshservice/constants/common/form-callbacks/common';
import { GLOBAL_WORKSPACE_DISPLAY_ID, BELONGS_TO_LOOKUP_DATA_SOURCE_MAP } from 'freshservice/constants/workspace/common';

import { set } from '@ember/object';
import { deepCloneNestedObject } from 'freshservice/utils/common';

import FieldUtils from 'freshservice/utils/field-utils';
import translatePaths from 'freshservice/utils/translate-path-value';
import { MAJOR_INCIDENT } from 'freshservice/constants/app-constants';
import { BUSINESS_AGENT_RESTRICTED_MODULES } from 'freshservice/constants/modules';

const CUSTOM_FIELDS_PREFIX = 'customFields.';

const ADD_CC_FIELD_CONFIG = (intl) => {
	return {
		name: 'addCC',
		position: null,
		inputType: 'render-component',
		fieldOptions: {
			componentPath: 'app-components/requester-fields/add-cc'
		},
		fields: [{
			name: 'ccEmails',
			label: intl.t('fs.form.cc_label'),
			inputType: 'auto-complete',
			editable: true,
			required: false,
			fields: [],
			optionLabelPath: 'details',
			optionTargetPath: 'results',
			renderInPlace: true,
			fieldClasses: 'add-cc-field',
			link: '/search/autocomplete/requesters',
			placeholder: intl.t('fs.common.search'),
			fieldOptions: {
				multiple: true,
				creatable: true,
				allowCreateOnBlur: true,
				allowCommaSeparatedValues: true,
				modifySearchQuery: FieldUtils.modifyEmailSearchQuery
			}
		}]
	}
};

const EMAIL_RENDER_COMPONENT = {
	name         : 'email-component',
	inputType    : 'render-component',
	position: null,
	fieldOptions : {
		componentPath : 'app-components/requester-fields/requester-yield'
	},
	fields: []
}

// This field will be visible when the ticket type is SR
const REQUESTED_FOR_EMAIL_FIELD_CONFIG = (intl, currentAccount, options) => {
	let canAllowAction = !currentAccount.hasTempFeature('agent_cannot_add_requester');
	return {
		name: 'requestedForId',
		label: intl.t('fs.form.requested_for'),
		position: null,
		allowNull: true,
		inputType: 'auto-complete',
		editable: true,
		link: '/search/autocomplete/requesters',
		placeholder: intl.t('fs.common.search'),
		optionTargetPath: 'results',
		optionLabelPath: 'details',
		renderInPlace: true,
		required: false,
		hidden: true, // By default hide the field, when ticketFormFields.meta.visible_type_field is 'true' and type field selected value is 'Service Request' we will show this field
		fieldOptions: {
			multiple: false,
			creatable: canAllowAction,
			allowClear: true,
			allowRenderLikeSIC: options.allowRenderLikeSIC,
			allowCreateOnBlur: canAllowAction,
			modifySearchQuery: FieldUtils.modifyEmailSearchQuery
		},
		requiredForClosure: false
	}
};

/**
 * @description
 * This method will update the field config for new entities like ticket, problem, change
 * @param {Object} options - options object which contains field config based on entity, Supported options - {defaultFieldMap, module, fieldsConfig}
 * @param {[TicketFormField]} fields - TicketFormField's array
 * @param {Service} intl - intl Service
 * @param {Object} fieldMap - Map Object which contains field type map
 * @param {Service} currentAccount - currentAccount Service
 * @param {Service} currentUser - currentUser Service
 * @param {Service} agentsGroups - agentsGroups Service
*/
const NEW_ENTITY_FORM_CALLBACK = (options, fields, intl, fieldMap, currentAccount, currentUser, agentsGroups, locationsService) => {
	const isMSPEnabled = currentAccount.msp;

	const isTicketModule = options.module === 'ticket';
	const isChangeModule = options.module === 'change';
	const isAlert = options.isAlert;
	const isFirehydrantSource = isTicketModule && options.model?.isFirehydrantSource;
	let formSchema = [];
	// creates config with given options
	const buildFieldConfig = (field, fieldType, _options) => {
		return fieldMap[fieldType](field, intl, { ...options, ..._options }, currentAccount, fields, locationsService);
	};

	/**
	 * if custom object is enabled, modifySearchQuery method used to modify query param
	 * Currently, it's going to enable to ticket module
	 **/
	const modifyFieldOptions = (fieldOptions, conditions) => {
		return {
			...fieldOptions,
			hasDefaultChoices: true,
			searchEnabled: true,
			sendFieldsDataAsQueryParams: true,
			// we can reuse the same func which is already present in form serv
			// if the func is present it will call with its own arguments
			// this, passed args then called args
			modifySearchQuery: FieldUtils.modifySearchQuery.bind(this, {
				fieldsToAddQueryParams : conditions || [],
				currAccId: currentAccount.id,
				workspaceId: options.workspaceId
			}),
			optionsComponent: "ui-components/dropdown/options-component/lazy-load",
			lazyLoadOptions: true
		}
	}

	fields.forEach((field) => {
		const skipRendering = field.deleted || field.belongsToSection || hideAgentOrCustomerField(options.showCustomerFields, field) || options.excludedFields?.includes(field.fieldType); // Skip rendering fields that are present inside sections (has `sectionMappings` filled)

		if (!skipRendering && field.fieldType in options.defaultFieldMap) {
			let fieldConfig;
			let fieldType = options.defaultFieldMap[field.fieldType];

			// if options.showCustomerFields is true, show field label for customer
			if (options.showCustomerFields) {
				field.label = field.labelForCustomers;
			}

			// --- 1. Date and date time fields
			if (field.fieldType === 'custom_date') {
				fieldType = field.dateOnly ? 'date-field' : 'date-time-field';
			}

			// ---2. Section field
			const hasSections = field.sections?.length > 0;
			const isMajorIncidentModule = options.subModule === MAJOR_INCIDENT;
			const isSectionField = (field.fieldType === 'custom_dropdown' || isMajorIncidentModule) && hasSections;
			if (isSectionField) {
				fieldType = 'section-field';
			}

			// --3. extend default field config which is common to all field types and override them with page level field config
			let _options = {
				...DEFAULT_FIELD_CONFIG_FOR_ANY_TYPE,
				...options.fieldConfig[field.fieldType],
				removeDefaultPrefixForCustomFields: true,
				appendPrefixForCustomFields: CUSTOM_FIELDS_PREFIX,
				disableCamelize: !field.defaultField
			};

			if (field.fieldType === 'default_department' && currentAccount.hasFeature('department_search')) {
				fieldType = 'auto-complete';
				_options = {
					..._options,
					customLookup: true,
					fieldOptions: {
						creatable: false,
						multiple: false,
						allowClear: true
					}
				}
			}

			// TODO: Can remove this once backend changes are done
			if(field.lookupConfig?.data_source && LOOKUP_DATA_SOURCE_MAP[field.lookupConfig.data_source] === 'locations') {
				fieldType = 'auto-complete';
			}

			if (isChangeModule && field.helptext) {
				_options['hint'] = {
					helpText: field.helptext,
					renderAsPlainText: true //render helpText as plain text since its value can be configured by user and it may contain scripts or html tags
				}
			}

			if(options.workspaceId){
				_options['workspaceId'] = options.workspaceId;
			}

			// -4. Update the field config which are common to all pages and depends on dynamic conditions like field type, custom fields
			_options = UPDATE_COMMON_FIELD_CONFIG_PROPS({
				..._options,
				restrictBusinessAgents: BUSINESS_AGENT_RESTRICTED_MODULES.includes(options.module)
			}, field.fieldType, agentsGroups);

			// Passing options.name as type for ticket_type
			// --- type field name mismatch between ticket form field response and create tickets api
			if(field.name === 'ticket_type') {
				_options.name = 'type';
			}

			// -5. Build the field config by passing the final options
			fieldConfig = buildFieldConfig(field, fieldType, _options);

			// ---6. Update mandate attrs
			fieldConfig['requiredForClosure'] = field.requiredForClosure;

			// --7. If is alertTicket in details page, should disabled source and type
			if((isFirehydrantSource ||isAlert) && ['default_ticket_type', 'default_source'].includes(field.fieldType)) {
				fieldConfig.editable = false;
			}

			if(field.name === 'ticket_type') {
				fieldConfig.optionLabelPath = 'label';
				FieldUtils.modifyChoicesForField(fieldConfig.getChoices, 'ticket_type', intl);
			}

			if(field.name === 'workspace_id' && (options.filterWorkspaceChoices)) {
				fieldConfig.getChoices = fieldConfig.getChoices.filter(choice => options.workspacesToShow?.includes?.(+choice.id))
			}

			if (field.name === 'planned_effort') {
				fieldConfig.placeholder = fieldConfig.placeholder || intl.t('fs.common.effort_placeholder');
			}

			if(field.name === 'tags') {
				translatePaths(fieldConfig, intl);
			}

			if(field.name === 'source') {
				fieldConfig.getChoices = field.choices.filter(choice => choice.visible);
			}

			// Change type options can be disabled via field manager
			// In form fields api response, both enabled and disabled fields will be sent with additional attribute visible:true/false
			if(field.name === 'change_type') {
				fieldConfig.getChoices = field.choices.filter(choice => choice.visible);
			}

			// Todo: Tickets details team will migrate their date pickers to newer date pickers
			// options?.utc false is passed from new-form except for ticket module for now
			if(options?.utc === false && (fieldConfig.inputType === 'date-time-split-field' || fieldConfig.inputType === 'date-field')) {
				fieldConfig.fieldOptions['utc'] = false;
			}

			if (isMajorIncidentModule && fieldConfig.name === 'type') {
				fieldConfig.fields?.forEach(sectionField => {
					set(sectionField, 'disableCamelize', true);
				});
			}

			if(fieldConfig.inputType === 'date-time-split-field') {
				fieldConfig.fieldOptions = {
					...fieldConfig.fieldOptions,
					twentyFourHrFormat: currentUser.istwentyFourHrFormat,
					allowCreateOnBlur: true,
				}
			}

			if(fieldConfig.isSectionField) {
				fieldConfig.fields.forEach(sectionField => {
					// Sections can contain copied/duplicate fields (two sections can have the same field).
					// By setting position to null, the fields will be positioned based on their order in the
					// array within the parent field's section, not by their common/shared `position` property.
					sectionField.position = null;
					if(sectionField.inputType === 'date-time-split-field') {
						sectionField.fieldOptions = {
							...sectionField.fieldOptions,
							twentyFourHrFormat: currentUser.istwentyFourHrFormat,
							allowCreateOnBlur: true
						}
					} else if(currentAccount.hasTempFeature('ticket_custom_lookup') && sectionField.inputType === 'auto-complete'){
						//modifying dynamic section custom object lookup field query params

						/* eslint-disable no-unused-vars */
						for(let childSectionField of field.sections) {
							let conditions = childSectionField.bo_lookup_field_conditions[sectionField.id] || [];
							if(conditions.length) {
								sectionField.fieldOptions = modifyFieldOptions(sectionField.fieldOptions, conditions);
								break;
							}
						}
					}
				});
			}
			// Determine the correct workspace parameter based on data source and mode
			const isUserDataSource = field.lookupConfig?.data_source in BELONGS_TO_LOOKUP_DATA_SOURCE_MAP;
			const queryParam = isMSPEnabled && isUserDataSource ? 'belongs_to_workspace_id' : 'workspace_id';

			// NOTE: This logic determines whether to append the proper workspace-related query parameter
			// (either 'workspace_id' or 'belongs_to_workspace_id' depending on MSP mode and data source type)
			// to the fieldConfig link for lookup/autocomplete fields. It ensures that the parameter is only
			// added if it's not already present, the field has a workspaceId defined (and it's not global workspace in MSP mode),
			// and it's not a default field. See tests in new-form/component-test.js ("MSP_ENV:"...) for behavior.
			const shouldAppendWorkspaceId =
				fieldConfig.link &&
				field.workspaceId &&
				!field.defaultField &&
				!fieldConfig.link.includes(`${queryParam}=`) &&
				(!isMSPEnabled || (isMSPEnabled && field.workspaceId !== GLOBAL_WORKSPACE_DISPLAY_ID));

			if (shouldAppendWorkspaceId) {
				const separator = fieldConfig.link.includes('?') ? '&' : '?';
				fieldConfig.link += `${separator}${queryParam}=${field.workspaceId}`;
			}

			// if custom object is enabled, bo_id will have value
			if(field.lookupConfig?.bo_id) {
				fieldConfig.fieldOptions = modifyFieldOptions(fieldConfig.fieldOptions, field.lookupConfig?.condition_fields)
			}

			// Adding hintPosition without checking presence of hint as there are scenarios where dynamic hint texts which are not configured via field manager need to be shown for fields
			if (isChangeModule) {
				let isChangeDetailsPagePropertyForm = options.formType === 'CHANGE_DETAILS_PROPERTY_FORM';

				FieldUtils.addPlaceholderOptionForDropdownField(fieldConfig, field);

				if (isChangeDetailsPagePropertyForm) {
					let fieldClasses = fieldConfig.fieldClasses ? fieldConfig.fieldClasses.split(','): [];
					fieldClasses.push('field-with-label-containing-hint');
					fieldConfig.fieldClasses = fieldClasses.join(' ');

					fieldConfig.fieldOptions = { ...fieldConfig.fieldOptions, wrapLabel: true };
				} else {
					// No need to set hintPosition for change property form as it will be rendered inside label
					fieldConfig.fieldOptions = { ...fieldConfig.fieldOptions, hintPosition: 'bottom' };
				}
			}

			let canAllowAction = !currentAccount.hasTempFeature('agent_cannot_add_requester');

			// ---8. Pushing Add CC field object after requester field
			if (field.fieldType === 'default_requester') {
				// allow to add requester manually only if below feature is disabled
				if (isChangeModule) {
					const requesterFieldSearchURL = requesterFieldSearchUrl(field);
					set(fieldConfig, 'link', requesterFieldSearchURL);
				}
				set(fieldConfig, 'fieldOptions', {
					creatable: canAllowAction,
					multiple: false,
					allowClear: true,
					allowCreateOnBlur: canAllowAction,
					allowRenderLikeSIC: options.allowRenderLikeSIC,
					modifySearchQuery: FieldUtils.modifyEmailSearchQuery,
					hintPosition : 'bottom'
				});

				let emailFieldConfig = deepCloneNestedObject(EMAIL_RENDER_COMPONENT);
				emailFieldConfig.fields.push(fieldConfig);
				formSchema.push(emailFieldConfig);
				if (isTicketModule) {
					formSchema.push(ADD_CC_FIELD_CONFIG(intl));
				}
				formSchema.push(REQUESTED_FOR_EMAIL_FIELD_CONFIG(intl, currentAccount, options));
			} else {
				// handle other modules
				if(!isTicketModule) {
					if(field.fieldType === 'default_requester' && options?.subType === 'association') {
						// TODO: Enable creatable & allowCreateOnBlur by details team
						set(fieldConfig, 'fieldOptions', {
							creatable: true,
							multiple: false,
							allowClear: true,
							allowCreateOnBlur: true
						});
					}
				}
				formSchema.push(fieldConfig);
			}
		}
	});

	/**
	 * Move maintenance field to the bottom of change form fields list
	 * In legacy - maintenance window field will be rendered after Attachments, before planning section
	 * In ember, since maintenance window is rendered along with other fields using dynamic form,
	 * rendering it as a last form field rather having it after attachments section*/

	if (isChangeModule) {
		let maintenanceFieldIndex = formSchema.findIndex(field => field.name === 'change_window_id');
		let maintenanceField = formSchema.splice(maintenanceFieldIndex, 1);
		formSchema.push(maintenanceField[0]);
	}

	return formSchema;
};

const hideAgentOrCustomerField = (showCustomerFields , field) => {
	return showCustomerFields ? !field.displayedToCustomers : (field.displayedToAgents === false);
}

export {
	NEW_ENTITY_FORM_CALLBACK,
	CUSTOM_FIELDS_PREFIX
};
