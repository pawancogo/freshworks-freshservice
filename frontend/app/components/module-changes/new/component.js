import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { action, set } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { A } from '@ember/array';


import AllyUtils from 'freshservice/utils/ally-utils';
import { MODULE_URLS } from 'freshservice/utils/common';
import { MODULE_CONFIG } from 'freshservice/constants/changes/module-config';
import { PLANNING_FIELD_TYPES } from 'freshservice/constants/changes/module-config';
import {
	NEW_CHANGE_FIELDS_MAP,
	CHANGE_DEFAULT_SELECTED_OPTIONS,
	CHANGE_MATCHING_WINDOW_PAYLOAD,
	CHANGE_SIDEBAR_TOP_SPACING
} from 'freshservice/constants/changes/new-change';
import { hookDynamicBannerBasedCalc, sidebarHeightCalcForNewFullPage } from 'freshservice/utils/common';
import { NEW_CHANGE_FIELD_CONFIG } from 'freshservice/constants/common/form-field-configs/new-entity/change';
import { ASSET_COLLISION_URL_NEW_CHANGE, D42_ASSET_COLLISION_NEW_URL } from 'freshservice/constants/changes/common';
import { PRIMARY_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';

export default class ModuleChangesNewComponent extends Component {
	@service intl;
	@service fetch;
	@service store;
	@service moment;
	@service currentUser;
	@service moduleFields;
	@service currentAccount;
	@service marketplaceAdapter;
	@service('changes') changesService;
	@service('appLoaded') appLoadedService;
	@service('eager-rts-details-nav') eagerRtsDetailsNavService;

	@tracked hasAppsList = localStorage.getItem('hasAppsForNewChangeSidebar') === 'true';
	@tracked isMKPLoading = true;
	@tracked assetCollisionResult;
	@tracked toggleAssetCollisionModal = false;
	@tracked toggleBlackoutWindowModal = false;
	@tracked blackoutWindow;
	@tracked toggleMaintenanceWindowModal = false;
	@tracked selectedTemplateId;
	@tracked selectedWorkspaceId;
	@tracked selectedWorkspaceName;
	@tracked sidebarAppsLoaded;
	@tracked hasSidebarApps;

	// To do - need to handle it while handling mkp apis - added it temporarily to create page layout with mkp apps
	applicationWidgetIcon = {
		id: "",
		svgName: "",
		widgetClass: "ticket-quick-icon",
		tooltipText: "",
		tooltipClass: "info-tooltip-container quick-action-tooltip"
	};
	defaultWidgetIcons = null;
	defaultSelectedWidget = '';
	// Ends here


	moduleConfig = {
		module: MODULE_CONFIG.module,
		defaultSelectedOptions: CHANGE_DEFAULT_SELECTED_OPTIONS,
		listView: 'changes.view',
		detailsView: 'changes.show.index',
		fieldsMap: NEW_CHANGE_FIELDS_MAP,
		fieldConfig: NEW_CHANGE_FIELD_CONFIG,
		filterWorkspaceChoices: this.currentAccount.isMultiWorkspaceMode,
		workspacesToShow: this.currentUser.getPrivilegedWorkspaces('create_changes').map(ws => +(ws.id)),
		uniqueId: 'create-new-change',
		enableTemplate: true,
		allowRenderLikeSIC: false,
		userHasViewPrivilege: this.currentUser.hasAbility('view_changes'),
		hasEmberListEnabled: true,
		hasEmberShowEnabled: true,
		formTitle: 'fs.changes.new_change',
		maintenanceWindowHintComponent: MODULE_CONFIG.maintenanceWindowHintComponent
	};
	fetchTemplateQueryParam = { use_limit: false }

	get breadcrumbs() {
		return  [
			{
			  title: this.intl.t("fs.modules.Changes"),
			  testId: 'go-to-list-page',
			  linkToPjax: {
				transitionTo:{
					name: "changes.view.index"
				}
			  },
			},
			{
				title: this.intl.t("fs.common.breadcrumbs.change"),
				testId: 'changes-bc'
			}
		];
	}

	get shouldShowSidebar() {
		return this.hasAppsList
	}

	get shouldShowSidebarApps() {
		// This is only called when workspace level app installation is enabled
		return this.selectedWorkspaceId && this.sidebarAppsLoaded && this.hasSidebarApps;
	}

	get emptyStateMessage() {
		if (!this.selectedWorkspaceId) {
			return this.intl.t('fs.marketplace.select_workspace_to_load_apps');
		} else if (this.sidebarAppsLoaded && !this.hasSidebarApps) {
			return this.intl.t('fs.marketplace.no_apps_found_in_workspace', { workspace_name: this.selectedWorkspaceName });
		}

		return null;
	}

	get defaultWorkspaceId() {
		return this.currentAccount.isSingleWsMode ? PRIMARY_WORKSPACE_DISPLAY_ID : null;
	}

	constructor() {
		super(...arguments);
		this.setSelectedWorkspace(this.defaultWorkspaceId);
		this.resetSidebarAppsState();
		this.appLoadedService.addHandler(this.initializeMarketplaceManager);
	}

	@action
	addBannerListener() {
		hookDynamicBannerBasedCalc([{
			el: document.querySelector('.change-new-sidebar'),
			setElmCustomProperty: 'height',
			additionalTopSpacing: CHANGE_SIDEBAR_TOP_SPACING
		}]);
	}

	@action
	onStickStateChangeCB(state) {
		sidebarHeightCalcForNewFullPage({
			el: document.querySelector('.change-new-sidebar'),
			setElmCustomProperty: 'height',
			stickyState: state?.isSticky,
			additionalTopSpacing: CHANGE_SIDEBAR_TOP_SPACING
		});
	}

	@action
	async initializeMarketplaceManager() {
		AllyUtils.focusToElement('.form-title');
		this.isMKPLoading = true;
		await this.marketplaceAdapter.initializeMarketplaceManager({ page: 'newChange' });
	
		let apps = await this.marketplaceAdapter.getApps({ location: 'new_change_sidebar' });
		this.hasAppsList = apps.length > 0;
		this.isMKPLoading = false;
	
		// Storing hasAppsForNewChangeSidebar in local storage so that for sub sequent loading of new change page we can show initial page layout based on apps list presence
		localStorage.setItem('hasAppsForNewChangeSidebar', this.hasAppsList);
	}

	@action
	async onTemplateChangeCallback(templateSelectionData) {
		const {
			entityData: model,
			templateModelData,
			templateId
		} = templateSelectionData;

		this.changesService.prefillPlanningFieldsToModel(model, templateModelData);

		if (this.currentAccount.workspace_level_app_installation_enabled) {
			if (this.selectedTemplateId !== templateId) {
				this.selectedTemplateId = templateId;
				this.handleWorkspaceChange(model?.workspaceId || this.defaultWorkspaceId);
			}
		} else {
			// When New form template change, need to trigger background and sidebar mkp apps again, so they can update new form based on mkp app code.
			this.initializeMarketplaceManager();
		}
	}

	@action
	onBeforeSaveCallback(model) {
		this.changesService.attachPlanningFieldsToModel(model);
	}

	@action
	associateMaintenanceWindow() {
		// scroll to MW and focus
		this.toggleMaintenanceWindowModal = false;
		document.querySelector('[formserv-field-name="changeWindowId"]').scrollIntoView();
	}

	@action
	triggerSaveFromMatchingWindows(windowType) {
		// close matching window confirmation modal
		if (windowType) this[windowType] = false;
		this.changesService.triggerChangeSaveFromMatchingWindows();
	}

	@action
	async handleMatchingWindows(modelSchema, associatedAssets,formSchema) {
		const matchingWindowRes = await this.changesService.fetchMatchingWindowInfo(modelSchema, associatedAssets);

		let maintenanceWindowField = formSchema.fields.findBy('name', 'change_window_id');

		if (matchingWindowRes) {
			if (matchingWindowRes.blackout_found) {
				this.blackoutWindow = {
					name: matchingWindowRes.blackout_window.name,
					id: matchingWindowRes.blackout_window.id
				};
				this.toggleBlackoutWindowModal = true;
			} else {
				if (!maintenanceWindowField.editable || maintenanceWindowField.hidden) {
					//Don't trigger maintenance window popup if field is disabled or hidden due to Business rule action or if maintenance window field already has value
					this.changesService.triggerChangeSaveFromMatchingWindows();
				} else if (matchingWindowRes.maintenance_found && !modelSchema.changeWindowId) {
					this.toggleMaintenanceWindowModal = true;
				} else {
					this.handleAssetCollision(modelSchema);
				}
			}
		}
	}

	@action
	onFormLoadCallback() {
		this.eagerRtsDetailsNavService.initialize('change');
	}

	@action
	onWorkspaceChange(selectedWorkspaceId) {
		if (this.currentAccount.workspace_level_app_installation_enabled && this.selectedWorkspaceId !== selectedWorkspaceId) {
			this.handleWorkspaceChange(selectedWorkspaceId);
		}
	}

	@action
	onSidebarAppLoad(appsPresent) {
		if (this.currentAccount.workspace_level_app_installation_enabled) {
			this.sidebarAppsLoaded = true;
			this.hasSidebarApps = appsPresent;
		}
	}

	handleWorkspaceChange(workspaceId) {
		this.setSelectedWorkspace(workspaceId);
		this.resetSidebarAppsState();
	}

	resetSidebarAppsState() {
		this.sidebarAppsLoaded = false;
		this.hasSidebarApps = false;
	}

	setSelectedWorkspace(workspaceId) {
		this.selectedWorkspaceId = workspaceId;
		this.selectedWorkspaceName = workspaceId !== null ? this.currentAccount.getWorkspaceNameById(workspaceId) : null;
	}

	async handleAssetCollision(modelSchema) {
		let d42AssetCollisionURL = this.currentAccount.isD42Enabled ? D42_ASSET_COLLISION_NEW_URL : ASSET_COLLISION_URL_NEW_CHANGE;
		try {
			this.assetCollisionResult = await this.changesService.handleAssetCollision(modelSchema, MODULE_CONFIG.module, modelSchema.assets, d42AssetCollisionURL);
			if (this.assetCollisionResult?.collision) {
				this.toggleAssetCollisionModal = true;
			} else {
				this.changesService.triggerChangeSaveFromMatchingWindows();
			}
		} catch (errorResponse) {
			this.changesService.triggerHandleFormSubmitFailure(errorResponse, 'FETCH_SERVICE_CALL');
		}
	}

	willDestroy() {
		super.willDestroy(...arguments);

		// We need to remove planning field models from store on component destroy, otherwise they will become stale as we don't have change -> planning fields belongs to association
		this.changesService.unloadPlanningFields();

		this.eagerRtsDetailsNavService.routeBasedDestroy('change');
	}
}
