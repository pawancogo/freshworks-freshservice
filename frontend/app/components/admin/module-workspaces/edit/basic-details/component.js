import Component from '@glimmer/component';
import { action } from '@ember/object';
import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import { inject as service } from "@ember/service";
import { isITWorkspaceType } from 'freshservice/utils/workspace';
import { isEmpty } from '@ember/utils';
import {
		IT_WORKSPACE_SOLUTION_ARTICLE,
		BUSINESS_WORKSPACE_SOLUTION_ARTICLE
} from 'freshservice/constants/admin/workspace';
import window from 'ember-window-mock';

import translatePaths from 'freshservice/utils/translate-path-value';
import { WORKSPACE_FORM, WORKSPACE_ERROR_CODES, WORKSPACE_FIELDS, TOAST_MESSAGES, API_URLS } from 'freshservice/constants/workspace/common';

export default class AdminModuleWorkspacesEditBasicDetailsComponent extends Component {
	@service intl;
	@service router;
	@service flashMessages;
	@service currentAccount;
	@service currentUser;
	@service currentAccount;
	@service fetch;
	@service workspaces;
	@service store;
	@service('service-worker') serviceWorkerService;

	@tracked isImgCropSectionShown = false;
	@tracked publishServiceItems = true;
	@tracked publishSolutionArticle = true;
	@tracked showRestrictUnRestrictWSConfirmModal = false;
	@tracked showRestrictWsConversionModal = false;
	@tracked workspaceAgents = [];
	@tracked selectedAdmins = [];
	@tracked wsAdminsList = [];
	@tracked publishWSModal = false;
	@tracked showEditWSModal = false;
	@tracked showDeleteWSModal = false;
	// User inputs in edit ws form are sanitized in the backend, and should get reflected in the page only post save.
	// Hence below line is added to avoid direct model modification from form inputs.
	@tracked workspaceModelData = {...this.workspaceModel.toJSON()};
	@tracked showMappingPresentWarning;

	deleteWorkspaceName = '';
	workspaceModel = this.args.workspaceModel;
	formSchema = translatePaths(WORKSPACE_FORM, this.intl);
	hasDataMigrationTool = this.currentAccount.hasTempFeature('ws_data_migration');
	isITWS = isITWorkspaceType(this.workspaces.getWorkspaceObjectById(this.workspaceModel.id));

	get isSandbox(){
		return this.currentAccount.isSandbox;
	}

	get workspacePortals() {
		return this.workspaceModel.supportPortals?.map((portal) => {
			portal.portalSettingsUrl = portal.portalDesigner ?
				this.router.urlFor('portal-customise.index', portal.id) :
				`/admin/portal/${portal.id}/template#portal-settings`;
			return portal;
		}) || [];
	}

	get showPortalInfo() {
		return this.isISTMMultiportalEnabled && this.workspacePortals.length > 0;
	}

	get isISTMMultiportalEnabled() {
		return this.currentAccount.hasTempFeature('esm_multiple_portals_itsm') && this.currentAccount.hasFeature('multiple_portals_itsm');
	}

	get showInfoTitle() {
		return !this.currentAccount.isEsmCloudType;
	}

	get hasNoAgents() {
		return this.workspaceModel.agentIds.length === 0;
	}

	get isDeleteDisabled() {
		if (this.isNonWsManagerInResWs) return false;
		/* istanbul ignore next */
		if (this.workspaceModel.approvalRequired) return true;
		return this.isNonManagerOfRestrictedsWs || (!this.currentUser.isPlayGod) || this.disableCreateWorkspace || !this.workspaceModelData.deletableWorkspace;
	}

	get isNonWsManagerInResWs() {
		return this.currentUser.isPlayGod && this.isNonManagerOfRestrictedsWs;
	}

	get hasManageWsPermission() {
		return this.currentUser.hasAbility('manage_workspace', this.workspaceModel.id);
	}

	get hasManageWsPermissionExceptGlobalWS() {
		return this.currentUser.hasAbility('manage_workspace', this.workspaceModel.id, { excludeGlobalWS: true });
	}

	get singleWSPortalConfig() {
		let singleWSportalList = this.workspacePortals.filter((portal) => portal.mappedOnlyToThisWorkspace);
		let config = {
			showWarning: false,
			portalNameList: ''
		}
		if(isEmpty(singleWSportalList)) {
			return config;
		}
		config.showWarning = true;
		config.portalNameList = singleWSportalList.map((portal) => portal.name).join(', ');
		return config;
	}

	get hasAdminsSelected() {
		return this.selectedAdmins.length === 0;
	}

	get restrictWSEdit() {
		if (!this.workspaceModel.restricted) return false;
		return !this.hasManageWsPermissionExceptGlobalWS;
	}

	get restrictMoreOptionsButton() {
		if (this.workspaceModel.approvalRequired) return true;
		if (this.isNonWsManagerInResWs) return false;
		return this.restrictWSEdit;
	}

	get restrictWsConversionOptions() {
		if (!this.isITWS) return this.workspaceAgents;
		return this.workspaceAgents.filter((agent) => {
			return agent.license_type !== 'business_agent';
		});
	}

	get restrictSliderConfig() {
		return {
			modalDescription: this.intl.t('fs.workspaces.restricted_ws_converion_modal_manager_desc', { link: 'https://support.freshservice.com/en/support/solutions/articles/50000005659'}),
			title: this.intl.t('fs.workspaces.add_workspace_manager'),
			searchPlaceholder: this.intl.t('fs.workspaces.add_manager_placeholder'),
			addManagerDescription: this.intl.t('fs.workspaces.ws_admins_info_new'),
			submitButtonText: this.intl.t('fs.form.button.convert'),
		};
	}

	get disableRestrictOrUnrestrict() {
		return this.hasNoAgents || this.isNonManagerOfRestrictedsWs;
	}

	get isNonManagerOfRestrictedsWs() {
		return this.workspaceModel.restricted && !this.args.workspaceAgents[this.currentUser.userId]?.isWorkspaceManager;
	}

	get moreOptionsTooltipText() {
		return this.workspaceModel.approvalRequired 
			? this.intl.t("fs.common.aria.ws_approval_tooltip") 
			: this.intl.t("fs.common.aria.more_options");
	}

	get canShowRestrictUnrestrictOption() {
		return !this.isNonWsManagerInResWs && this.workspaceModelData.publishableWorkspace && this.hasManageWsPermission;
	}

	get workspaceArticleUrl() {
		if(this.isITWS)
			return IT_WORKSPACE_SOLUTION_ARTICLE;
		return BUSINESS_WORKSPACE_SOLUTION_ARTICLE;
	}

	get wsTitleDesc() {
		if(this.isITWS)
			return "fs.workspaces.it_workspace_desc";
		return "fs.workspaces.business_workspace_desc";
	}

	get wsInfoTitle() {
		if(this.isITWS)
			return "fs.workspaces.it_workspace";
		return "fs.workspaces.business_workspace";
	}

	get restrictOrUnrestrictWorkspaceTitle() {
			return this.workspaceModel.restricted ? 'fs.workspaces.convert_to_unrestricted_workspace' : 'fs.workspaces.convert_to_restricted_workspace';
		}

	get restrictOrUnrestrictWsDescription() {
		return this.workspaceModel.restricted ? 'fs.workspaces.convert_to_unrestricted_desc' : 'fs.workspaces.convert_to_restricted_desc';
	}

	@action
	async toggleShowDeleteWsModal() {
		if(this.hasDataMigrationTool) {
			const searchParams = new URLSearchParams();
			searchParams.append('workspace_id', this.workspaceModel.id);
			let result = null;
			try {
				result = await this.fetch.request(`data-migration-mappings?${searchParams.toString()}`, { method: 'GET' });
				this.showMappingPresentWarning = result && result?.data_migration_mappings?.length > 0;
			}
			catch(e) {
				this.showMappingPresentWarning = false;
			}
		}
		this.showDeleteWSModal = !this.showDeleteWSModal;
	}

	@action
	deleteWorkspace() {
		let url = API_URLS.WORKSPACE_URL;
		let options = {
			method: 'PUT',
			body: { workspace: { state: 'archived' }}
		};
		this.fetch.request(this.intl.formatMessage(url, { workspaceId: this.workspaceModel.id }), options)
		.then((res) => {
			if(res.approval_created){
				this.showDeleteWSModal = false;
				this.flashMessages.success(this.intl.t("fs.workspaces.res_workspace_approval", {workspace_name: this.workspaceModel.name}));
				window.location.href = `/a/admin/workspaces/${this.workspaceModel.id}/edit`;
			} else {
				// dispatch event to workspace switcher (public/javascripts/app/workspace/workspace_switcher.js) to update the switcher
				document.dispatchEvent(new CustomEvent('workspaceUpdated', {detail: { deleted: true }}));
				document.dispatchEvent(new CustomEvent('updateWorkspaceQuickAdd'));
				this.workspaceModel.unloadRecord();
				this.flashMessages.success(this.intl.t("fs.workspaces.workspace_deleted", {workspace_name: this.workspaceModel.name}));
				const isAccountHasSingleWorkspace = this.currentUser.getPrivilegedWorkspaces('view_admin').length == 1;
				if((this.currentAccount.currentWorkspaceId == this.workspaceModel.id) || isAccountHasSingleWorkspace) {
					this.showDeleteWSModal = false;
					// need to refresh if user is in current deleted workspace or account moved to single workspace
					window.location.href = '/a/admin/workspaces';
				} else {
					this.router.transitionTo("admin.workspaces.index");
				}
				this.serviceWorkerService.deleteSWCache(this.workspaceModel.id);
			}
		}).catch(()=>{
			this.flashMessages.danger(this.intl.t(TOAST_MESSAGES.GENERIC_ERROR));
		});
	}

	@action
	publishWorkspace() {
		this.workspaceModel.state = 'active';
		this.workspaceModel.save({
			adapterOptions: {
				publishServiceItems: this.publishServiceItems,
				publishSolutionArticle: this.publishSolutionArticle
			}
		})
		.then(() => {
			document.dispatchEvent(new CustomEvent('workspaceUpdated'));
			this.flashMessages.success(
				this.intl.t("fs.workspaces.publish_workspace_success", { workspace_name: this.workspaceModel.name })
			);
			this.publishWSModal = false;
		}).catch((error)=>{
			this.handleErrors(error);
		})
	}

	setWorkspaceLogoData(logoData) {
		this.workspaceModel.workspaceLogo = logoData;
	}

	@action
	hideBasicDetailsSection(value) {
		this.isImgCropSectionShown = value;
	}

	@action
	restrictOrUnrestrictWorkspace() {
		if(this.workspaceModel.restricted) {
			this.convertWSToRestrictedOrUnrestricted(false);
		} else {
			this.workspaceAgents = Object.values(this.args.workspaceAgents); // get non workspace admins
			this.wsAdminsList = [];
			this.selectedAdmins = [];
			this.showRestrictUnRestrictWSConfirmModal = false;
			let managerList = this.workspaceAgents.filter((agent) => agent.isWorkspaceManager);
			let hasWsManager = managerList.length > 0;
			this.showRestrictWsConversionModal = !hasWsManager;
			if (hasWsManager) {
				this.wsAdminsList = managerList;
				this.convertWSToRestrictedOrUnrestricted(true);
			}
		}
	}

	@action
	convertWSToRestrictedOrUnrestricted(convertToRestricted) {
		let options = { method: 'PUT' };
		let url;
		if(convertToRestricted) {
			options = Object.assign(options, { body: { user_ids: this.wsAdminsList.map((admin) => admin.id) } });
			url = API_URLS.CONVERT_TO_RESTRICTED;
		} else {
			url = API_URLS.CONVERT_TO_UN_RESTRICTED;
		}
		this.fetch.request(this.intl.formatMessage(url, { workspaceId: this.workspaceModel.id }), options)
		.then(()=>{
			this.workspaceModel.restricted = convertToRestricted;
			if(!convertToRestricted) {
				this.showRestrictUnRestrictWSConfirmModal = false;
			}
			this.workspaceModel.save().then(() => {
				if(convertToRestricted) {
					this.showRestrictWsConversionModal = false;
					this.flashMessages.success(this.intl.t('fs.workspaces.converted_workspace_to_restricted', { workspace_name: this.workspaceModel.name }));
					if(!this.args.workspaceAgents[this.currentUser.userId]) {
						// redirect to manage workspace page if user (account wide admin) who converted workspace is not an agent in workspace.
						window.location.href = '/a/admin/workspaces';
					}
				} else {
					this.flashMessages.success(this.intl.t('fs.workspaces.converted_workspace_to_non_restricted', { workspace_name: this.workspaceModel.name }));
				}
				document.dispatchEvent(new CustomEvent('workspaceUpdated'));
				this.args.getWorkspaceAgentsList.perform();
			});
		}).catch((error)=>{
			if(error.message) {
				this.flashMessages.danger(error.message);
			}
		})
	}

	@action
	addAdmins() {
		this.wsAdminsList = this.wsAdminsList.concat(this.selectedAdmins);
		this.selectedAdmins = [];
		this.workspaceAgents = this.workspaceAgents.filter((agent)=>{
			return !this.wsAdminsList.some((selectedAgent) => selectedAgent.id === agent.id)
		});
	}

	@action
	onAdminRemove(agent) {
		this.wsAdminsList = this.wsAdminsList.filter((admin) => admin.id != agent.id);
		this.workspaceAgents = this.workspaceAgents.concat(agent);
	}

	@action
	onEditWSModelClose() {
		this.workspaceModel.rollbackAttributes();
		this.showEditWSModal = false;
	}

	@action
	updateWorkspace() {
		if(this.workspaceModel.hasDirtyAttributes) {
			this.updateWorkspaceModel.perform();
		} else {
			this.showEditWSModal = false;
		}
	}

	@(task(function*() {
		let { validations } = yield this.workspaceModel.validate();
		if(!validations.isValid) {
			return;
		}
		yield this.workspaceModel.save()
			.then(() => {
				this.loadUpdatedWSModel.perform();
				document.dispatchEvent(new CustomEvent('workspaceUpdated'));
				this.flashMessages.success(this.intl.t(TOAST_MESSAGES.UPDATE_SUCCESS));
				this.showEditWSModal = false;
			}).catch((error)=>{
				this.handleErrors(error);
			})
	}).drop()) updateWorkspaceModel;

	@(task(function*() {
		// Take the updated data from model after text fields are sanitized in backend.
		const workspaceModel = yield this.store.findRecord('workspace', this.workspaceModel.id, { reload: true })
		this.workspaceModelData = {...workspaceModel.toJSON()};
		this.args.setWorkspaceModelData(this.workspaceModelData);
	}).drop()) loadUpdatedWSModel;

	handleErrors(error) {
		let duplicateNameError;
		if(error.errors) {
			let nameError = error.errors.find(err => err.field == WORKSPACE_FIELDS.NAME);
			duplicateNameError = nameError && nameError.code === WORKSPACE_ERROR_CODES.DUPLICATE_VALUE;
		}
		if(duplicateNameError){
			this.flashMessages.danger(this.intl.t(TOAST_MESSAGES.NAME_TAKEN));
		} else {
			this.flashMessages.danger(error.errors[0].message || this.intl.t(TOAST_MESSAGES.GENERIC_ERROR));
		}
	}

	willDestroy() {
		super.willDestroy(...arguments);
		this.workspaceModel.rollbackAttributes();
	}
}
