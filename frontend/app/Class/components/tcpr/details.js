import Component from '@glimmer/component';

import { action } from '@ember/object';
import { getOwner } from '@ember/application';
import { assert } from '@ember/debug';
import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { isPresent } from '@ember/utils';
import { pluralize } from 'ember-inflector';
import { equal } from 'macro-decorators';
import { next, later } from '@ember/runloop';

import translatePaths from 'freshservice/utils/translate-path-value';
import { bannerListener, stickyStateHandler } from 'freshservice/utils/tcpr/details';

// Constants
import { getShowPageRoute, ARRAY_UTILS } from 'freshservice/utils/common';
import { rollbackCustomFields } from 'freshservice/utils/rollback-custom-fields-util';
import { DEFAULT_TABS, RESPONSIVE_TAB_NAV_CONFIG, BG_LOADABLE_TABS } from 'freshservice/constants/common/details/tabs/main';
import { CHANGE_STATUS_ID_BY_VALUE } from 'freshservice/constants/changes/common';
import { RELEASE_STATUS_ID_BY_VALUE } from 'freshservice/constants/releases/common';
import { calculateDueByDateMenuPosition } from 'freshservice/utils/sla-status';
import { MODULES_WITH_EDIT_DUEBY_IN_SUMMARY } from 'freshservice/constants/app-components/summary-constants';
import { isMkpSupported } from 'freshservice/constants/marketplace-util';
import { attachStickyStatusEventCb, handleStickyEvent } from 'freshservice/utils/tcpr/common';
import { applyHiddenTabs, resetHiddenTabs } from 'freshservice/utils/business-rule-executor';
import { JIRA } from 'freshservice/constants/widgets-sidebar/common';

export default class TCPRDetailsComponent extends Component {
	@service intl;
	@service fetch;
	@service store;
	@service moment;
	@service router;
	@service currentUser;
	@service agentsGroups;
	@service propertyForm;
	@service flashMessages;
	@service currentAccount;
	@service nativeIntegration;
	@service entityAssociations;
	@service('appLoaded') appLoadedService;
	@service('module-fields') moduleFieldsService;
	@service('agents-groups') agentsGroupsService;
	@service('keyboard-shortcuts.pcr-details') pcrDetailsShortcutsService;
	@service('project') projectService;
	@service permissionManager;
	@service marketplaceAdapter;
	@service widgetsSidebar;
	@service marketplaceAdapter;

	@tracked tabs = [];
	@tracked tabCount = {};
	@tracked hiddenTabs = {};
	@tracked openEditorType;
	@tracked associatedModulesList = [];
	// to be consumed by internal association components
	@tracked associationCallbacks = {};
	@tracked shortcutTracker = {
		notes: false,
		tasks: false
	}

	@tracked isFormFieldsLoading = true;
	@tracked stickySeparatorClassName = '';

	// common
	// this can be used when some functions from the child needs to be called in parent to cause a side effect in child component
	@tracked registeredCallbacks = {};

	@equal('moduleConfig.module', 'change') isChangeModule;

	responsiveTabConfig = RESPONSIVE_TAB_NAV_CONFIG;
	childReferences = {};

	get bgLoadTabs() {
		return BG_LOADABLE_TABS[this.moduleConfig.module] || [];
	}

	get entityHumanDisplayId() {
		return `#${this.model.humanDisplayId}`;
	}

	get jiraAppInstalled() {
		return this.nativeIntegration.isAppInstalled(JIRA);
	}

	get entityListViewLegacyUrl() {
		return `itil/${pluralize(this.moduleConfig.module)}`;
	}

	get detailsPageTitle() {
		return `[#${this.model.id}] ${this.model.subject}`;
	}

	get model() {
		return this.args.model;
	}

	get isNotesLoaded() {
		return document.querySelector('#common-note-tab');
	}

	get isTasksLoaded() {
		return document.querySelector('#entity-task-tab');
	}

	get currentTabName() {
		return this.router.currentRoute?.queryParams?.['current_tab'];
	}

	get options() {
		return {
			resetEditorType: this.resetEditorType,
			openEditorType: this.openEditorType,
			isDependenciesLoading: this.fetchPlanningFields.isRunning
		}
	}

	get modelState() {
		let STATUS_ID_BY_VALUE;
		if(this.moduleConfig.module === 'change') {
			STATUS_ID_BY_VALUE = CHANGE_STATUS_ID_BY_VALUE;
		} else if(this.moduleConfig.module === 'release') {
			STATUS_ID_BY_VALUE = RELEASE_STATUS_ID_BY_VALUE;
		}

		const isClosed = this.model.currentStatus === STATUS_ID_BY_VALUE['CLOSED'] // modules - tpc
			|| this.model.currentStatus === STATUS_ID_BY_VALUE['COMPLETED']; // module release

		return {
			isDeleted: this.model.deleted,
			isClosed
		}
	}

	//TODO: use permission manager
	get canViewTimeEntries() {
		const hasTimeTrackingFeature = this.currentAccount.hasTimeTrackingFeature;
		const isInvalidEntity = this.modelState.isDeleted; // hide accordion for deleted change
		const hasViewScope = this.currentUser.hasScopedAbilities(['view_time_entries'], this.model);

		return hasTimeTrackingFeature && !isInvalidEntity && hasViewScope;
	}

	get existingPlanningFields() {
		return this.store.peekAll(`${this.moduleConfig.module}-planning-field`).filterBy(`${this.moduleConfig.module}Id`, +this.model.id);
	}

	constructor(opts, ...args) {
		// Assert mandatory params
		assert(
			'moduleConfig data is required to load TCPR details component',
			isPresent(opts.moduleConfig)
		);

		assert(
			'options data is required to load TCPR component',
			isPresent(opts.options)
		);

		super(...args);
		this.setupPage(opts);
		this.setTrackerForShortcut();

		this.fetchEntityTabs.perform();
		this.fetchPlanningFields.perform();
		this.appLoadedService.addHandler(this.initializeThirdPartyAPI);

		next(() => this.attachStickyStatusEvent());

		this.pcrDetailsShortcutsService.context = {
			addNote: () => this.permissions.notes.create && this.openFormModal('notes'),
			addTask: () => this.permissions.tasks.create && this.openFormModal('tasks'),
		};
	}

	setupPage(opts) {
		this.moduleConfig = opts.moduleConfig;
		this.modulePlural = pluralize(this.moduleConfig.module);
		this.iconName = pluralize(this.moduleConfig.module);
		this.permissions = this.permissionManager.getManager(this.moduleConfig.module).computePermissions({
			model: this.model,
			page: 'details'
		});

		this.generateAssociationsConfig = opts.options.generateAssociationsConfig;
		this.generateAssociationsPermissions = opts.options.generateAssociationsPermissions;
		this.fieldsCopyFromParent = opts.options.fieldsCopyFromParent;

		this.formConstants = opts.formConstants;
		this.moduleConfigForDetails =  {
			module: opts.moduleConfig.module,
			excludedFields: opts.formConstants?.excludedFields,
			fieldsMap: opts.formConstants?.fieldsMap,
			fieldConfig: translatePaths(opts.formConstants?.fieldConfig, this.intl),
			editable: this.permissions.canEdit,
			formType: opts.formConstants?.formType,
			allowRenderLikeSIC: opts.formConstants?.allowRenderLikeSIC
		};
	}

	setTrackerForShortcut() {
		let params = this.router.currentRoute?.queryParams;
		let type = params?.current_tab;
		let hasPermission = (type === 'notes' && this.permissions.notes.create) || (type === 'tasks' && this.permissions.tasks.create);
		if(hasPermission && (params?.source_page === 'list') && type) {
			this.shortcutTracker[type] = true;
		}
	}

	initMkpManager() {
		const page = this.moduleConfig.module;

		if (isMkpSupported(page)) {
			this.marketplaceAdapter.initializeMarketplaceManager({
				page: page,
				context: this.model.displayId
			});
		}
	}

	attachStickyStatusEvent() {
		const showSeparatorCb = () => (this.stickySeparatorClassName = 'sticky-separator');
		attachStickyStatusEventCb(this.moduleConfig.module, showSeparatorCb);
	}

	detachStickyStatusEvent() {
		handleStickyEvent(false);
	}

	@(task(function * () {
		try {
			let response = yield this.model.fetchTabs();

			this.tabs = [...DEFAULT_TABS, ...response];
			this.associatedModulesList = this.tabs?.map(({ associated_modules }) => associated_modules)?.flat()?.without?.(undefined) || [];

			// Check if any tab needs to be hidden (via BR, etc) ?
			this.applyHiddenTabs();

			this.tabCount = this.tabs.reduce((x,y) => { return { ...x, [y.name]: y.count || 0 } }, {});
		} catch {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}).drop()) fetchEntityTabs;

	@(task(function * () {
		try {
			let newPlanningFields = yield this.store.query(`${this.moduleConfig.module}-planning-field`, {
				adapterOptions: {
					moduleId: this.model.id
				}
			});

			let deletedFields = ARRAY_UTILS.difference(this.existingPlanningFields, newPlanningFields);
			deletedFields.forEach(field => field.unloadRecord());
		} catch {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}).drop()) fetchPlanningFields;

	get cardConfigs() {
		return this.generateAssociationsConfig({
			intl: this.intl,
			parentModel: this.model,
			permissions: this.associationPermissions,
			moment: this.moment,
			currentUser: this.currentUser,
			currentAccount: this.currentAccount,
			projectService: this.projectService
		});
	}

	get associationPermissions() {
		return this.generateAssociationsPermissions({
			parentModel: this.model,
			currentAccount: this.currentAccount,
			currentUser: this.currentUser,
			projectService: this.projectService
		});
	}

	// dynamically computed properties via additionalOptions actions
	get associationsAdditionalOptions() {
		let permissions = this.associationPermissions;
		let showDropdown = false;

		if(this.moduleConfig.module === 'change') {
			showDropdown = permissions.scopedEditEntity && (permissions.viewTickets || permissions.viewProblems || permissions.hasProject || permissions.viewReleases);
		} else if(this.moduleConfig.module === 'release') {
			showDropdown = permissions.scopedEditEntity && permissions.viewChanges;
		}

		return {
			associatedModules: this.associatedModules,
			detachAssociatedModules: this.detachAssociatedModules,
			switchToAssociationsTab: this.switchToAssociationsTab,
			showDropdown,
			cardConfigs: this.cardConfigs,
			cardCount: this.cardConfigs.filter(card => card.renderAsCard).length,
			associatedModulesList: this.associatedModulesList,
			// for quick actions where callbacks will be updated
			updateAssociationDependencies: this.updateAssociationDependencies,
			fieldsCopyFromParent: this.fieldsCopyFromParent,
			updateAssociationCardsLoadStatus: this.updateAssociationCardsLoadStatus
		};
	}

	get quickActionsAssociationOptions() {
		// associationsAdditionalOptions is consumed via compute helper so modifying it will throw error,
		// so using this getter for quick actions
		return {
			...this.associationsAdditionalOptions,
			associationCallbacks: this.associationCallbacks
		}
	}

	get isRTL() {
		return this.currentUser.isRtl;
	}

	@action
	onTabCountUpdate(count, tabName) {
		this.tabCount = { ...this.tabCount, [tabName]: count };
	}

	@action
	updateAssociationDependencies(data) {
		this.associationCallbacks = data.callbacks;
	}

	// Used for navigating to associations tab.
	@action
	switchToAssociationsTab() {
		const openedTab = this.router?.currentRoute?.queryParams?.current_tab;
		if (!openedTab || (openedTab && openedTab !== 'associations')) {
			this.updateTabPaneFn?.('associations');
		}
	}

	@action
	associatedModules(module) {
		if (module && !this.associatedModulesList.includes(module)) {
			this.associatedModulesList.push(module);
			this.associatedModulesList?.uniq?.();
		}
	}

	@action
	detachAssociatedModules(moduleName) {
		let modelNameIndex = this.associatedModulesList.indexOf(moduleName);
		if (modelNameIndex > -1) {
			this.associatedModulesList.splice(modelNameIndex, 1);
		}
	}

	@action
	additionalOptions(tabName) {
		return this[`${tabName}AdditionalOptions`] || null;
  }

	@action
	setMultiTabNavFn(multiTabNavFn) {
		this.updateTabPaneFn = multiTabNavFn;
	}

	@action
	shortcutCallback(type) {
		if(this.shortcutTracker[type]) {
			// this method is triggered on did-insert of tab components and the tracked prop openEditorType is observed on did-update from same comp,
			// the did-update wont get triggered if the tracked prop modification is not done in next loop
			// Above is a behavior change in ember post 3.21 and hence next needs to be added - https://github.com/emberjs/ember.js/issues/19403
			next(() => {
				this.openEditorType = type;
				this.shortcutTracker[type] = false;
			});
		}
	}

	@action
	onTabSelect() {
		this.resetControllerParams();
	}

	@action
	resetControllerParams() {
		let showController = getOwner(this).lookup(`controller:${getShowPageRoute(pluralize(this.moduleConfig.module))}`);
		if(showController.source_page) {
			// remove source page when landed from details page and switching to another tab from details page
			showController.set('source_page', null);
		}
		if(this.moduleConfig.module === 'change' && showController.topic) {
			// remove topic when landed from change details page and switching to another tab from details page
			showController.set('topic', null);
		}
	}

	@action
	openFormModal(type) {
		this.resetControllerParams();
		this.switchTab(type);
		if((type === 'notes' && !this.isNotesLoaded) || (type === 'tasks' && !this.isTasksLoaded)) {
			this.shortcutTracker[type] = true;
		} else {
			this.openEditorType = type;
		}
	}

	@action
	switchTab(tabName, afterAction) {
		const openedTab = this.currentTabName;

		if (!openedTab || (openedTab && openedTab !== tabName)) {
			this.updateTabPaneFn?.(tabName);
		}
		afterAction?.();
	}

	@action
	resetEditorType() {
		this.openEditorType = null;
	}

	@action
	calculateDateMenuPosition(trigger) {
		if(MODULES_WITH_EDIT_DUEBY_IN_SUMMARY.includes(this.moduleConfig.modulePlural)) {
			return calculateDueByDateMenuPosition(trigger, this.isRTL, '.tcpr-summary-fields-wrap');
		}
	}

	@action
	onStickStateChangeCB(state) {
		stickyStateHandler(state);

		later(() => { this.calculateDateMenuPosition(); }, 300);
	}

	@action
	addBannerListener() {
		bannerListener();
	}

	@action
	afterFieldsFetchedCallback() {
		this.isFormFieldsLoading = false;
		this.initMkpManager();
	}

	@action
	setChildReference(component, childReference) {
		this.childReferences[component] = childReference;
	}

	@action
	redirectCB() {
		this.router.transitionTo(`${this.modulePlural}.view`);
	}

	@action
	refreshModel() {
		getOwner(this).lookup(`route:${getShowPageRoute(this.modulePlural)}`).refresh();
	}

	// Use this action to traverse to another model from exiting show page.
	@action
	reRouteModel(modelDisplayId) {
		this.router.transitionTo(`${this.modulePlural}.show`, modelDisplayId);
	}

	@action
	onFieldChangeCallback(model, property) {
		// the scope of associations changes if group/agent has changed
		if(property === 'groupId') {
			this.entityAssociations.reset(this.moduleConfig.module);
		}
	}

	@action
	afterSubmitCallback() {
		// after submit of property form, the associations data will be refetched, in case of
		// SR to INC or vice versa, some of the associations needs to be refetched or if the scope of
		// associations changes if group/agent has changed
		this.entityAssociations.reset(this.moduleConfig.module);
	}

	// Native integration is initialized only after hero-component of current entity tab is loaded
	// This is to improve the hero component load time
	@action
	initializeThirdPartyAPI() {
		this.nativeIntegration.fetchInstalledApplications.perform(this.moduleConfig.module);
	}

	@action
	applyHiddenTabs() {
		this.hiddenTabs = applyHiddenTabs(this.model);
	}

	willDestroy() {
		super.willDestroy(...arguments);

		this.hiddenTabs = {};
		resetHiddenTabs(this.model);

		this.nativeIntegration.resetIntegrationData();
		this.pcrDetailsShortcutsService.resetContext();

		this.detachStickyStatusEvent();

		// Rollback all changed attributes in the model upon destroy.
		rollbackCustomFields(this.model);
		this.propertyForm.resetDataAfterUpdateSuccess();
		this.model.rollbackAttributes();
	}
}
