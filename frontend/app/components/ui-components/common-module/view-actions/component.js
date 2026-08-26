import Component from '@glimmer/component';

import { action } from '@ember/object';
import { task } from 'ember-concurrency';
import { computed } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { getOwner } from '@ember/application';
import { pluralize } from 'ember-inflector';
import { isEmpty } from "@ember/utils";

import { EMPLOYEE_JOURNEY_MODULES, MODULE_VIEW_VISIBILITY, PCR_MODULES, PCR_DEFAULT_VIEW_STRINGS, USE_VIEW_NAMES_FOR_MODULES } from 'freshservice/constants/module-view';
import { HTTP_STATUS_CODES } from 'freshservice/constants/http-status-codes';
import { LIST_VIEW_ACTIONS_FORM_SCHEMA, LIST_VIEW_ACTIONS_WITHOUT_AGENT_IN_GROUPS } from 'freshservice/constants/common/form-schemas/list';

import AllyUtils from 'freshservice/utils/ally-utils';
import translatePaths from 'freshservice/utils/translate-path-value';
import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';
import { isWorkspaceMultiSelect, sendWorkspaceDataInView, canUpdateView } from 'freshservice/utils/module-view';

const CREATE_PROPERTIES = ['name', 'visibility', 'groupId'];
const VIEW_PROPERTIES = ['name', 'visibility', 'groupId', 'orderBy', 'orderType'];

export default class UiComponentsCommonModuleViewActionsComponent extends Component {
	config = this.args.config;

	@service intl;
	@service fetch;
	@service store;
	@service currentUser;
	@service agentsGroups;
	@service flashMessages;
	@service currentAccount;
	@service('module-fields') moduleFieldsService;

	// modal states
	@tracked deleteViewModal = false;
	@tracked createViewModal = false;
	@tracked updateViewModal = false;

	@tracked selectedViewProperties = {};
	@tracked selectedView = this.args.selectedView || {};

	get workspaceId(){
		return this.args.workspaceId;
	}

	get isMultiWorkspaceMode(){
		return this.currentAccount.isMultiWorkspaceMode;
	}

	@computed('selectedView.{queryHash,advancedQueryHash}')
	get isViewModified() {
		return this.selectedView.hasDirtyAttributes;
	}

	get skipSaveForModifiedView() {
		return this.args.saveSkippedViews.includes(this.selectedView.id);
	}

	get agentsGroupsVisibilityOptionNA() {
		return EMPLOYEE_JOURNEY_MODULES.includes(this.config.module);
	}

	@computed('args.workspaceId', 'agentsGroups.agentsGroupsUpdated')
	get formSchema() {

		if(this.agentsGroupsVisibilityOptionNA) {
			return translatePaths(LIST_VIEW_ACTIONS_WITHOUT_AGENT_IN_GROUPS(this.currentUser), this.intl);
		}
		let groups = [];
		let hasAccessForGroups = this.currentUser.groups;
		let workspaceData;

		if(this.currentUser.isAdmin) {
			groups = this.agentsGroups.groups.map(group => ({ id: group.id, name: group.name }));
		} else {
			groups = this.agentsGroups.groups.filter(group => {
				if(hasAccessForGroups.includes(+group.id)) return group;
			}).map(group => ({ id: group.id, name: group.name }));
		}

		if (this.isMultiWorkspaceMode) {
			const selectedWorkspaces = this.selectedView.queryHash?.find(hash => hash.condition === 'workspace_id')?.value
			if(isWorkspaceMultiSelect(this.currentAccount, this.config.module) && selectedWorkspaces?.length > 1) {
				workspaceData = {
					type: 'multi_local',
					label: this.intl.t('fs.common.all_agents_in_selected_workspace')
				};
			}
			else if(this.workspaceId == GLOBAL_WORKSPACE_DISPLAY_ID){
				workspaceData = {
					type: 'global',
					label: this.intl.t('fs.common.all_agents_in_account')
				};
			}
			else{
				const workspaceChoices = this.moduleFieldsService.workspaceChoices || this.args.workspaceChoices;
				let workspace = workspaceChoices?.find((choice)=> choice.id == this.workspaceId);
				workspaceData = {
					type: 'local',
					label: this.intl.t('fs.common.all_agents_in_workspace', {name: workspace?.name })
				};
			}
		}
		const permissions = this.args.config?.viewActions?.permissions;
		return translatePaths(LIST_VIEW_ACTIONS_FORM_SCHEMA(this.currentUser, groups, workspaceData, { permissions, module: this.config.module }), this.intl);
	}

	constructor() {
		super(...arguments);
		this.moduleService = getOwner(this).lookup(`service:${pluralize(this.config.module)}`);
	}

	handleError(e) {
		if(e.code === HTTP_STATUS_CODES.Forbidden || e.code === HTTP_STATUS_CODES.NotFound) {
			this.flashMessages.danger(this.intl.t('fs.errors.generic_error'));
		} else {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}

	hasAccessForView({ visibility, userId, groupId }) {
		let hasAccess = +userId === this.currentUser.userId && +visibility === MODULE_VIEW_VISIBILITY.ONLY_ME;
		let allAgentsAccess = +visibility === MODULE_VIEW_VISIBILITY.ALL_AGENTS;
		let groupAccess = groupId === null || (this.config.module === 'alert' && groupId === undefined) || this.currentUser?.groups.includes(+groupId);
		return hasAccess || allAgentsAccess || groupAccess;
	}

	@(task(function* () {
		let { validations } = yield this.selectedView.validate();

		if(validations.isValid) {
			let viewProperties = {
				...this.selectedView.getProperties(...VIEW_PROPERTIES),
				orderBy: this.args.modelParams.order_by,
				orderType: this.args.modelParams.order_type,
			};

			if (this.args.hasAdvancedFiltersFeature) {
				//At any point only either filter type will be present in queryParams
				if(!isEmpty(this.moduleService.viewAdvancedQueryHash)) {
					viewProperties['advancedQueryHash'] = this.selectedView.advancedQueryHash;
					viewProperties['queryHash'] = null;
				} else {
					viewProperties['queryHash'] = this.selectedView.queryHash;
					viewProperties['advancedQueryHash'] = null;
				}
			} else {
				viewProperties['queryHash'] = this.selectedView.queryHash;
			}

			const newView = this.store.createRecord(this.config.moduleViewModel, viewProperties);

			if(!this.config.workspaceNotApplicable) {
				sendWorkspaceDataInView(newView, this.currentAccount, this.workspaceId, this.args.customWsFilter);
			}

			yield newView.save({ adapterOptions: { create: true, modelParams: this.args.modelParams } })
			.then((view) => {
				this.selectedView.rollbackAttributes();
				// update list view
				this.args.updateViews();
				this.createViewModal = false;

				if(this.hasAccessForView(view)) {
					// perform transition to, on parent
					this.args.callback('new', view);
					AllyUtils.announceInLiveRegion('#live-region-table-content', this.intl.t('fs.common.module_views.ally_labels.new_view_loading'));
				} else {
					this.args.callback('redirect', view);
				}
				this.flashMessages.success(this.intl.t('fs.common.module_views.created'));
			})
			.catch(this.handleError.bind(this));
		}

	}).drop())
	createView;

	@(task(function* (type, focusBacKTo) {
		let { validations } = yield this.selectedView.validate();
		if(validations.isValid) {
			if(!this.config.workspaceNotApplicable) {
				sendWorkspaceDataInView(this.selectedView, this.currentAccount, this.workspaceId, this.args.customWsFilter);
			}

			yield this.selectedView.save({ adapterOptions: { update: true, modelParams: this.args.modelParams } })
			.then((view) => {
				if(type === 'properties') {
					this.updateViewModal = false;
				}

				this.args.callback('update');

				if(this.hasAccessForView(view)) {
					document.querySelector(focusBacKTo)?.focus();
				} else {
					this.args.callback('redirect', view);
				}
				this.flashMessages.success(this.intl.t('fs.common.module_views.updated'));
			})
			.catch(this.handleError.bind(this));
		}

	}).drop())
	updateView;

	@(task(function* () {

		yield this.selectedView.destroyRecord()
		.then(() => {
			this.args.callback('delete');
			this.deleteViewModal = false;
			this.flashMessages.success(this.intl.t('fs.common.module_views.deleted'));

			AllyUtils.announceInLiveRegion('#live-region-table-content', this.intl.t('fs.common.module_views.ally_labels.default_view_loading'));
		})
		.catch(this.handleError.bind(this));

	}).drop())
	deleteView;

	@action
	hasPermission() {
		return (this.args.config?.viewActions?.permissions?.canManageView)
		|| (this.currentUser.isAdmin && this.currentUser.hasAbility('manage_agents')) || (+this.currentUser.userId === this.selectedView.userId);
	}

	@action
	showSaveBtn() {
		// show "save" tick icon only for same workspace_id
		if(this.isMultiWorkspaceMode && this.isViewModified) {
				const updatedWorkspaceId = this.selectedView.advancedQueryHash ? this.selectedView.advancedQueryHash?.all?.find(condition => condition.condition === 'workspace_id')?.value : this.selectedView.queryHash?.find(obj => obj.condition === 'workspace_id')?.value;

				if(isWorkspaceMultiSelect(this.currentAccount, this.config.module)) {
						return canUpdateView(this.selectedView, updatedWorkspaceId, this.moduleService.viewAdvancedQueryHash);
				} else {
						return !this.selectedView.default && (this.args.skipWorkspaceCheck || this.selectedView.workspaceId === +updatedWorkspaceId);
				}
		}
		return !this.selectedView.default;
}

	@action
	canPerformAction() {
		let isViewDefault = this.selectedView.default;
		let isViewEditable = this.selectedView.editable;

		return !isViewDefault && isViewEditable;
	}

	@action
	viewModalShown(type) {
		this.selectedViewProperties = this.selectedView.getProperties(...CREATE_PROPERTIES);
		if(type === 'new') {
			if (this.selectedView.default && !USE_VIEW_NAMES_FOR_MODULES.includes(this.config.module)) {
				let defaultModuleName = this.config.module;
				if (this.selectedView.id === 'incidents' || this.selectedView.id === 'service_requests') {
					defaultModuleName = this.selectedView.id;
				}
				let defaultView;
				if((PCR_MODULES.includes(defaultModuleName) && PCR_DEFAULT_VIEW_STRINGS.includes(this.selectedView.id)) || this.args.config.useTranslationForDefaultView) {
					defaultView = this.intl.t(`fs.common.module_views.${defaultModuleName}.${this.selectedView.id}`);
				} else {
					defaultView = this.intl.t(`fs.common.module_views.default_views.${this.selectedView.id}`, {
						module: this.intl.moduleName(defaultModuleName, { capital: true, plural: true })
					});
				}
				this.selectedView.name = `${this.intl.t('fs.common.copy_of')} ${defaultView}`;
			} else {
				this.selectedView.name = `${this.intl.t('fs.common.copy_of')} ${this.selectedView.name}`;
			}
		}
	}

	@action
	viewModalHidden() {
		// do not perform rollbackAttributes, as queryHash also will be removed
		this.selectedView.setProperties(this.selectedViewProperties);
		this.selectedViewProperties = {};
	}

	@action
	discardViewChanges() {
		this.selectedView.rollbackAttributes();
		this.args.callback('cancel');

		AllyUtils.announceInLiveRegion('#live-region-table-content', this.intl.t('fs.common.module_views.ally_labels.view_changes_discarded'));
		document.querySelector('.module-view-list-trigger')?.focus();
		document.querySelector('#view-query-form-reset')?.click();
	}

	@action
	onViewChange(viewId) {
		this.selectedView = this.store.peekRecord(this.config.moduleViewModel, viewId);
	}

	@action
	openModal(modalValue, e) {
		e.preventDefault();
		this[modalValue] = true;
	}
}
