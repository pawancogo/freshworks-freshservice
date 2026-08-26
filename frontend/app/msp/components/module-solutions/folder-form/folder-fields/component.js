import { tracked } from '@glimmer/tracking';
import { A } from '@ember/array';
import { set } from '@ember/object';
// utils
import translatePaths from 'freshservice/utils/translate-path-value';
import { deepCloneNestedObject } from 'freshservice/utils/common';
import { getAutocompleteSearchUrl } from 'freshservice/utils/workspace';

import FolderFields from 'freshservice/components/module-solutions/folder-form/folder-fields/component';
import { APPLICABLE_TO_VALUES_MAP, CLIENTS_AUTOCOMPLETE_SCHEMA, APPLICABLE_TO_OPTIONS, MSP_VISIBILITY_OPTIONS, VISIBILITY_OPTION_FIELD_MAP } from 'freshservice/constants/solutions/folder';
import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';

export default class MSPFolderFields extends FolderFields {
	@tracked visibilityOptions;
	@tracked copyOfVisibilityOptions;
	@tracked fetchOnlyGlobalWorkspaceGroups = true;

	applicableToOptions = APPLICABLE_TO_OPTIONS;
	requesterGroupFieldOptions = {
		allowExternalAction: true
	};
	clientAutocompleteSchema = deepCloneNestedObject(CLIENTS_AUTOCOMPLETE_SCHEMA);
	initialVisibility = this.model.visibility;
	canShowApplicableToField = true;
	canShowContactGroups = true;
	canShowWorkspaceOrDepartmentFields = false;

	constructor() {
		super(...arguments);

		translatePaths(this.clientAutocompleteSchema, this.intl);
		translatePaths(this.applicableToOptions, this.intl);
		this.setInitialApplicableToValue();
	}

	setInitialApplicableToValue() {
		if(this.args.editAction) {
			this.clientAutocompleteSchema.fieldOptions.selectedOptions = this.model.applicableToWorkspaces;
			if(this.isSpecificClientSelected) {
				this.visibilityOptions = this.visibilityOptions.filter(option => option.id !== VISIBILITY_OPTION_FIELD_MAP.allUsers);
			}
		} else {
			this.model.set('applicableToWorkspaceIds', A([GLOBAL_WORKSPACE_DISPLAY_ID]));
		}
	}

	setVisibilityFieldOptions() {
		this.visibilityOptions = deepCloneNestedObject(MSP_VISIBILITY_OPTIONS);
		translatePaths(this.visibilityOptions, this.intl);

		this.copyOfVisibilityOptions = deepCloneNestedObject(this.visibilityOptions);
	}

	clearRequesterGroupIdsByClientRemoval(model, property, value) {
		// 1. When Specific client is removed, clear requester group ids
		if(property === 'applicableToWorkspaces'
			&& value.length < this.model.applicableToWorkspaceIds.length
			&& this.isSpecificClientSelected && this.model.requesterGroupIds?.length) {
			// Clear requester group ids if any client is removed in specific client selection
			set(model, 'requesterGroupIds', A([]));
		}
	}

	updateApplicableToField(model, property) {
		if(property === 'applicableTo') {
			if(this.isSpecificClientSelected) {
				// remove "All users" from visibility options
				this.visibilityOptions = this.visibilityOptions.filter(option => option.id !== VISIBILITY_OPTION_FIELD_MAP.allUsers);
				if(this.initialVisibility === VISIBILITY_OPTION_FIELD_MAP.allUsers) {
					set(model, 'visibility', '2');
				}

				// when specific client is selected, and the visibility 6 (Requester groups) is selected
				// then clear requester group ids
				if(model.visibility === '6') {
					set(model, 'requesterGroupIds', A([]));
				}
			} else {
				const isAllUsersOptionPresent = this.visibilityOptions.find(option => option.id === '1');
				// add "All users" to visibility options if not present
				if(!isAllUsersOptionPresent) {
					this.visibilityOptions = deepCloneNestedObject(this.copyOfVisibilityOptions);
				}
				if(this.args.editAction) {
					set(model, 'visibility', this.initialVisibility);
				} else {
					set(model, 'visibility', VISIBILITY_OPTION_FIELD_MAP.allUsers);
				}
			}
			this.clientAutocompleteSchema.fieldOptions.selectedOptions = this.model.applicableToWorkspaces;
		}
	}

	get isSpecificClientSelected() {
		return this.model.applicableTo === APPLICABLE_TO_VALUES_MAP.SPECIFIC;
	}

	get canDisableRequesterGroupsField() {
		// 1. when solutions is multi-lingual
		// 2. when specific client is selected and no clients are selected
		return this.hasMultiLingual || (this.isSpecificClientSelected && !this.model.applicableToWorkspaceIds?.length);
	}

	get requesterGroupsAutocompleteUrl() {
		const config = {
			path: 'api/_/requester_groups/autocomplete',
			setHost: true,
			currentAccount: this.currentAccount,
		};
		if(this.isSpecificClientSelected) {
			config.workspaceIds = this.model.applicableToWorkspaceIds;
		} else {
			config.workspaceId = GLOBAL_WORKSPACE_DISPLAY_ID;
		}
		return getAutocompleteSearchUrl(config);
	}
}
