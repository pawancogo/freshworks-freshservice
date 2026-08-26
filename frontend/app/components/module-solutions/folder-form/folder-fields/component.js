import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import { isArray, A } from '@ember/array';
import { set, setProperties, action } from '@ember/object';
import { getOwner } from '@ember/application';
// utils
import translatePaths from 'freshservice/utils/translate-path-value';
import { deepCloneNestedObject } from 'freshservice/utils/common';
import { getFilteredPortalOptions } from 'freshservice/utils/modules/solution-article/common';

// constants
import { APPROVAL_TYPES, VISIBILITY_OPTIONS, ESM_VISIBILITY_OPTIONS, FOLDER_PROPERTIES, VISIBILITY_OPTION_FIELD_MAP, PORTAL_VISIBILITY_OPTION } from 'freshservice/constants/solutions/folder';
import { WORKSPACE_STATES, GLOBAL_WORKSPACE_TEMPLATE_TYPE } from 'freshservice/constants/workspace/common';

export default class FolderFields extends Component {
  @service store;
	@service flashMessages;
	@service currentAccount;
	@service intl;
	@service solutions;
	@service router;

  @tracked groupsAutocompleteUrl = '/api/_/groups/autocomplete';
	@tracked selectedWs;
	@tracked isDraftWsChoosen = false;
	@tracked model = this.args.model;
	@tracked hasModelError = false;
	@tracked folderValue = this.args.folderValue;
	breadcrumbs = this.args.breadcrumbs && [...this.args.breadcrumbs];
	queryParams = { 'queryParams': { 'page': 1 } };
	canShowWorkspaceOrDepartmentFields = true;

	approverTypes = APPROVAL_TYPES;
	visibilityOptionFieldMap = VISIBILITY_OPTION_FIELD_MAP;
	portalVisibilityOption = PORTAL_VISIBILITY_OPTION;

	constructor() {
		super(...arguments);
		this.setVisibilityFieldOptions();
		this.folderProperties = FOLDER_PROPERTIES(this.currentAccount.isMultiWorkspaceMode);
		translatePaths(APPROVAL_TYPES, this.intl);
		translatePaths(PORTAL_VISIBILITY_OPTION, this.intl);
		this.setIsDraftWsChoosen(this.model.categoryId);
		this.setInitialFolderValue();
		this.loadComponentDependecies();
	}

	setVisibilityFieldOptions() {
		this.visibilityOptions = deepCloneNestedObject(
			this.currentAccount.isMultiWorkspaceMode
			? ESM_VISIBILITY_OPTIONS : VISIBILITY_OPTIONS
		);
		translatePaths(this.visibilityOptions, this.intl);
	}

	setInitialFolderValue() {
		if(this.folderValue) {
			return;
		}
		this.model.isNew ? this.setParentIdForNew() : this.existingFolderLocation();
	}

	setParentIdForNew() {
		// To get the existing folder route
		let folderParentId = this.router.currentRoute?.params?.folder_id;
		if (!this.currentAccount.isSolutionFolderHierarchyAllowed) {
			this.model.parentId = undefined;
		} else {
			let parentFolder;
			if(folderParentId) {
				parentFolder = this.store.peekRecord('folder', folderParentId);
			}
			this.model.parentId = (folderParentId && !parentFolder.defaultFolder) ? folderParentId : undefined;
		}
		this.updateFolderValueForNew();
	}

	updateFolderValueForNew() {
		if(!this.model.parentId) {
			this.folderValue = this.model.categoryId ? [this.store.peekRecord('category', this.model.categoryId).name] : [];
			return;
		}

		//Remove parent breadcrumb name eg: Knowledge base
		this.breadcrumbs.shift();
		this.folderValue = this.breadcrumbs.map(folder => folder.title);
	}

	async existingFolderLocation() {
		let folderBreadCrumbs = await this.solutions.loadBreadCrumbs(this.model, this.queryParams);
		//Remove parent breadcrumb name eg: Knowledge base
		folderBreadCrumbs.shift();
		//Remove current folder name from breadcrumb
		folderBreadCrumbs.splice(-1);
		this.folderValue = folderBreadCrumbs.map(folder => folder.title);
	}

  get workspaces() {
		return this.store.peekAll('workspace').filter(workspace => workspace.state !== WORKSPACE_STATES.ARCHIVED && workspace.templateType !== GLOBAL_WORKSPACE_TEMPLATE_TYPE);
	}

	get hasDefaultLanguage() {
		return !this.solutions.hasMultiLingual || this.solutions.isDefaultLanguage;
	}

	get hasMultiLingual() {
		return this.solutions.hasMultiLingual && !this.solutions.isDefaultLanguage;
	}

	get hasFolderLocationError() {
		return this.hasModelError && (this.model.validations.attrs.categoryId?.isInvalid || this.model.validations.attrs.parentId?.isInvalid);
	}

	get shouldShowACLFields() {
		return !(this.currentAccount.isSolutionFolderHierarchyAllowed && this.model.parentId);
	}

	get canShowDepartmentField() {
		return this.canShowWorkspaceOrDepartmentFields && this.model.visibility === this.visibilityOptionFieldMap.departmentIds;
	}

	get canShowWorkspaceField() {
		return this.canShowWorkspaceOrDepartmentFields && this.model.visibility === this.visibilityOptionFieldMap.workspaceIds;
	}

	get requesterGroupsAutocompleteUrl() {
		const path = '/api/_/requester_groups/autocomplete';
		return this.folderProperties.hostURL ? `${this.folderProperties.hostURL}${path}` : path;
	}

	get canDisableRequesterGroupsField() {
		return this.hasMultiLingual;
	}

	get isMultiPortalsItsmEnabled() {
		return this.currentAccount.hasFeature('multiple_portals_itsm') && this.currentAccount.hasTempFeature('esm_multiple_portals_itsm');
	}

	get isMspAccount() {
		return this.currentAccount.msp || this.currentAccount.hasFeature('msp_plugin');
	}

	get showPortalFields() {
		return this.isMultiPortalsItsmEnabled && !this.isMspAccount && this.currentAccount.hasMultiplePortals && this.model.categoryId;
	}

	get showPortalOptions() {
		return this.filteredPortalOptions.length > 0 && this.model.portalAccessMode === 'specific';
	}

	get filteredPortalOptions() {
		return getFilteredPortalOptions({ 
			folderModel: this.model, 
			workspaceListItems: this.args.workspaceListItems || [], 
			store: this.store 
		});
	}

  async _setGroupsAutocompleteUrl(categoryId) {
		if (!this.fetchOnlyGlobalWorkspaceGroups && categoryId) {
			const category = await this.store.peekRecord('category', categoryId);
			this.groupsAutocompleteUrl = `/api/_/groups/autocomplete?workspace_id=${category?.workspaceId}`;
		} else {
			this.groupsAutocompleteUrl = '/api/_/groups/autocomplete';
		}
	}

	loadComponentDependecies () {
		this._setGroupsAutocompleteUrl(this.model.categoryId);
	}

	get translation() {
		return this.model.get(`translations.${this.solutions.currentLang}`);
	}

	handleFolderError(e) {
		if(isArray(e.errors) && e.errors[0].code === 'duplicate_value') {
			this.flashMessages.danger(this.intl.t('fs.solutions.folder.errors.name'));
		} else if(isArray(e.errors) && (typeof e.errors[0] === 'object')) {
			this.flashMessages.danger(e.errors[0].detail ? e.errors[0].detail.message : e.errors[0].message);
		} else {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}

	handleFolderSuccess() {
		let folderAction = this.args.editAction ? 'updated' : 'created';
		set(this, 'successfulSave', true);
		this.flashMessages.success(this.intl.t(`fs.solutions.actions.${folderAction}.folder`));

		// close modal after update/create
		this.args.editAction ? this.args.updateModal('editFolderModal', false) : this.args.updateModal('newFolderModal', false);

		// Update the entities content the folder list when the new folder is created inside the same parent folder as the current folder list
		if(this.model.parentId && this.router.currentRoute?.params?.folder_id === this.model.parentId) {
			getOwner(this).lookup(`route:${this.router.currentRouteName}`).refresh();
		}
	}

	setIsDraftWsChoosen(categoryId) {
		if (!categoryId) {
			return;
		}

		let category = this.store.peekRecord('category', categoryId);
		if (!category.workspaceId) {
			return;
		}

		let choosenWS = this.store.peekRecord('workspace', category.workspaceId);
		if (choosenWS) {
			this.isDraftWsChoosen = choosenWS.state === WORKSPACE_STATES.DRAFT;
			this.selectedWs = choosenWS.name;
		}
	}

	@(task(function* (folder) {
		let { validations } = yield folder.validate();
		let isApprovalValid;
		let approvalValidations;

		if(folder.hasApproval && !folder.parentId) {

			approvalValidations = yield folder.approvalSettings.validate();
			isApprovalValid = approvalValidations.validations.isValid;

		} else {
			isApprovalValid = true;
		}

		if (validations.isValid && folder.hasDirtyAttributes && isApprovalValid) {
			this.hasModelError = false;
			set(folder, 'translations', Object.assign({}, folder.get('translations')));
			yield folder.save().then(this.handleFolderSuccess.bind(this)).catch(this.handleFolderError.bind(this));

		} else {
			this.hasModelError = true;
		}

	}).drop()) dispatchAction;

	@action
	update(model, property, value) {

		if(property === 'hasApproval' && value === false) {
			setProperties(model, {
				'approvalSettings.approvalType': undefined,
				'approvalSettings.approverIds': A([])
			});
		}

		if (property === 'categoryId' && this.showPortalFields) {
			set(model, 'portalAccessMode', 'all');
			set(model, 'portalIds', A([]));
		}

		if (property === 'portalAccessMode' && value !== 'specific') {
			set(model, 'portalIds', A([]));
		}

		// to clear the requester group ids if any selected client is removed
		this.clearRequesterGroupIdsByClientRemoval?.(model, property, value); // defined in the msp component
		set(model, property, value);

		// @attr('raw') does not always set hasDirtyAttributes when only nested paths change
		// (e.g. translations.<lang>.name). Shallow-copy the root so save + dynamic-form
		// submit logic see the model as dirty.
		if (property.startsWith('translations.')) {
			const translations = model.get('translations') || {};
			set(model, 'translations', Object.assign({}, translations));
		}

		if (property === 'categoryId') {
			this._setGroupsAutocompleteUrl(value);
			this.setIsDraftWsChoosen(value);
		}

		this.updateApplicableToField?.(model, property); // defined in the msp component
	}

	/**
	 * @description
	 * Rollback a single attribute
	 */
	rollbackAttribute(model, property) {
		const attributeChange = model.changedAttributes()[property];

		if (attributeChange) {
			model.set(property, attributeChange[0]);
		}
	}

	@action
	onFieldChange(model, property, /*value*/) {
		if (property === 'visibility') {

			// There are 2 defense techniques to prevent invalid payloads.
			// 1. Validations - To make it blank
			// 2. Serializer - To remove the blanked keys from the payload

			// Rollback if the visibility is reset to old value. This is for better serialiser code
			const isVisibilityReset = !model.changedAttributes().visibility;
			if (isVisibilityReset) {
				this.rollbackAttribute(model, 'departmentIds');
				this.rollbackAttribute(model, 'groupIds');
				this.rollbackAttribute(model, 'requesterGroupIds');
				this.rollbackAttribute(model, 'workspaceIds');
			} else {
				// Reset to blank to pass validations. Eg. Switching to all from agent_groups, shouldn't have agent groups in the payload.
				setProperties(model, {
					departmentIds: A([]),
					groupIds: A([]),
					requesterGroupIds: A([]),
					workspaceIds: A([])
				});
			}

		}
	}
}
