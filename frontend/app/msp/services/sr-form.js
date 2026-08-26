import { inject as service } from '@ember/service';
import { set } from '@ember/object';

import SRFormService from 'freshservice/services/sr-form';
import REQ_FIELDS_CONFIG from 'freshservice/constants/service-requests/field-configs/requester-field-config';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';
import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';
import { LOOKUP_DATA_SOURCE_MAP_WITH_DEPARTMENTS } from 'freshservice/constants/common/form-field-configs/default';
import { LOOKUP_SEARCH_CONFIG } from 'freshservice/msp/constants/common/form-field-configs/default';
import { isSourceField } from 'freshservice/utils/form-field-utils/common';
import { WORKSPACE_SEARCH_CONFIG } from 'freshservice/msp/constants/common/service-request/detail/client-field';
export default class MSPSRFormService extends SRFormService {
	@service intl;
	@service currentAccount;
	constructor() {
		super(...arguments);
		this.skipLocationLookupLinkFromConfig = true;
	}

	async getWorkspaceChoicesWithoutSearchTerm(item) {
		let hasGlobalWorkspace = false;
		if(item.applicableToWorkspaceIds?.length) {
			hasGlobalWorkspace = item.applicableToWorkspaceIds.includes(GLOBAL_WORKSPACE_DISPLAY_ID);
		}
		const response = await this.fetch.request(WORKSPACE_SEARCH_CONFIG.getLink(item.id, hasGlobalWorkspace));
		return response[WORKSPACE_SEARCH_CONFIG.targetPath] || [];
	}

	@extendForMSP(EXTENSION_TYPE.CHILD)
	createLookUpFieldLink(field, formId, serviceRequest = {}) {
		const searchStrategyForEntity = window.WorkspaceStrategiesUtils?.getsearchVisiblityStrategy({
			strategy: this.currentAccount.mode,
			entity: LOOKUP_DATA_SOURCE_MAP_WITH_DEPARTMENTS[field.fieldOptions?.data_source]
		});
		const workspaceQueryParamName = LOOKUP_SEARCH_CONFIG[searchStrategyForEntity];
		let linkQuery = {
			field_name: field.formservFieldName,
			module: 'service_catalog',
			item_id: formId,
			...(serviceRequest.id && { requested_item_id: serviceRequest.id }),
			...(serviceRequest.workspaceId && workspaceQueryParamName && { [workspaceQueryParamName]: serviceRequest.workspaceId })
		}
		return Object.entries(linkQuery)
			.map(([key, value]) => key + '=' + encodeURIComponent(value))
			.join('&');
	}

	setLookUpDisabledState(field, serviceRequest = {}) {
		field.set('editable', serviceRequest.workspaceId ? true : false);
	}

	@extendForMSP(EXTENSION_TYPE.CHILD)
	setAutoCompleteConfigForLookupField(field, link, serviceRequest = {}) {
		this.setLookUpDisabledState(field, serviceRequest); // overriding in msp service

		serviceRequest.workspaceId && field.set('link', link);
		field.set('optionTargetPath', 'results');
		field.set('customLookup', true);
	}

	/**
	 * Updates lookup field URLs with workspace_id parameter when workspace is selected/changed
	 * Recursively processes all fields including nested fields in sections
	 * @param {number} selectedWorkspaceId - The ID of the selected workspace
	 * @param {Array} fields - Array of field configurations to process
	 */
	updateFieldsLinksOnWorkspaceChange(item, serviceRequest	) {
		const fields = this.store.peekAll('customField').filterBy('formId', item.formId);
		if (!fields?.length) return;

		fields.forEach(field => {
			if(!isSourceField(field)) return;
			this.setLookUpDisabledState(field, serviceRequest);
			field.set('link', `${field.fieldOptions.link}?${this.createLookUpFieldLink(field, item.formId, serviceRequest)}`);
			// Remove the field value when workspace changes as it may no longer be valid
			if (serviceRequest.customFields && field.name && serviceRequest.customFields[field.name]) {
				set(serviceRequest.customFields, field.name, undefined);
			}
		});
	}

	@extendForMSP(EXTENSION_TYPE.CHILD)
	async getRequesterFields(item, serviceRequest, shouldRenderClientField) {
		const reqForLookup = this.currentAccount.hasTempFeature('api_requested_for_lookup');
		const defaultLink = '/search/autocomplete/requesters';
		const reqForLookupLink = '/requested_for_choices'

		const requesterFields = REQ_FIELDS_CONFIG({
			intl: this.intl,
			canAddNewUser: !this.currentAccount.hasTempFeature('agent_cannot_add_requester'),
			reqForLookup,
			itemId: item.formId,
			currentAccount: this.currentAccount
		});

		// Skip workspace-specific logic if neither condition is met:
		// - workspaceId: Set when coming from ticket details, child SR, or query params
		// - shouldRenderClientField: Set by route to show the client selector field
		// will be true for preview translations
		if(!(serviceRequest?.workspaceId || shouldRenderClientField)) {
			return requesterFields;
		}

		const initialWorkspaceChoices = await this.getWorkspaceChoicesWithoutSearchTerm(item);
		// Check if workspace is already selected (from query param or pre-populated)
		const hasWorkspaceSelected = serviceRequest && (serviceRequest.workspaceId || serviceRequest.workspace);

		const searchStrategyForEntity = window.WorkspaceStrategiesUtils?.getsearchVisiblityStrategy({
			strategy: this.currentAccount.mode,
			entity: 'requesters'
		});
		const workspaceQueryParam = serviceRequest.workspaceId ? `?${LOOKUP_SEARCH_CONFIG[searchStrategyForEntity]}=${serviceRequest.workspaceId}` : '';

		// Helper function to update field state and clear service request value
		const updateFieldState = (field, link, isEditable, queryParam, isInitial = false) => {
			if(field) {
				set(field, 'editable', isEditable);
				isEditable && set(field, 'link', `${link}${queryParam}`);
				if (!isInitial && serviceRequest[field.name]) {
					set(serviceRequest, field.name, undefined);
				}
			}
		};

		// Find and update the email field to be initially disabled unless workspace is pre-selected
		const emailComponent = requesterFields.find(field => field.name === 'email-component');
		const emailField = emailComponent?.fields?.find(f => f.name === 'email');
		updateFieldState(emailField, defaultLink, hasWorkspaceSelected, workspaceQueryParam, true);

		// Find and update the CC email field to be initially disabled unless workspace is pre-selected
		const ccComponent = requesterFields.find(field => field.name === 'addCC');
		const ccEmailField = ccComponent?.fields?.find(f => f.name === 'ccEmails');
		updateFieldState(ccEmailField, defaultLink, hasWorkspaceSelected, workspaceQueryParam, true);

		// Update the requested for field to be initially disabled unless workspace is pre-selected
		const reqForSomeoneField = requesterFields.find(field => field.name === 'reqForSomeone');
		const requestedForField = reqForSomeoneField?.fields?.find(f => f.name === 'requestedFor');
		updateFieldState(requestedForField, reqForLookup ? reqForLookupLink : defaultLink, hasWorkspaceSelected, `${workspaceQueryParam}&item_id=${item.formId}`, true);

		// If workspace is already known (in ticket details, child SR),
		// don't show the client selector - just return requester fields with workspace context applied
		if(!shouldRenderClientField) {
			return requesterFields;
		}

		return [
			{
				name: 'workspace',
				inputType: 'render-component',
				label: this.intl.t('fs.common.workspace'),
				placeholder: this.intl.t('fs.common.placeholders.workspace'),
				editable: true,
				required: true,
				fieldOptions: {
					componentPath: 'module-service-request/detail/workspace-field',
					initialChoices: initialWorkspaceChoices,
					serviceItem: item,
					allowClear: true,
					optionsComponent: 'ui-components/dropdown/workspace/select-option',
					selectedItemComponent: 'ui-components/dropdown/workspace/selected-option',
					onChange: (selectedWorkspace) => {
						const workspaceQueryParam = selectedWorkspace ? `?${LOOKUP_SEARCH_CONFIG[searchStrategyForEntity]}=${selectedWorkspace.id}` : '';
						const isEditable = !!selectedWorkspace;

						// Update all requester fields
						updateFieldState(emailField, defaultLink, isEditable, workspaceQueryParam);
						updateFieldState(ccEmailField, defaultLink, isEditable, workspaceQueryParam);
						updateFieldState(requestedForField, reqForLookup ? reqForLookupLink : defaultLink, isEditable, `${workspaceQueryParam}&item_id=${item.formId}`);
						this.updateFieldsLinksOnWorkspaceChange(item, serviceRequest);
					}
				}
			},
			...requesterFields
		];
	}
}
