import Component from '@glimmer/component';

import { set, action } from '@ember/object';
import { getOwner } from '@ember/application';

import { A } from '@ember/array';
import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { next } from '@ember/runloop';

// Utils
import translatePaths from 'freshservice/utils/translate-path-value';
import { bannerListener, stickyStateHandler } from 'freshservice/utils/tcpr/details';

// Constants
import { MODULE_URLS, getStickyTopOffset } from 'freshservice/utils/common';
import { rollbackCustomFields } from 'freshservice/utils/rollback-custom-fields-util';
import { MODULE_CONFIG } from 'freshservice/constants/problems/module-config';
import { PROBLEM_EXCLUDED_FIELDS, PROBLEM_DETAILS_FIELDS_MAP } from 'freshservice/constants/problems/problem-property';
import { PROBLEM_DETAILS_FIELD_CONFIG } from 'freshservice/constants/common/form-field-configs/details/problem';
import { DEFAULT_TABS, RESPONSIVE_TAB_NAV_CONFIG } from 'freshservice/constants/common/details/tabs/main';
import { PROBLEM_STATUS_ID_BY_VALUE } from 'freshservice/constants/problems/common';
import { CLOSURE_RULE_AND_WIDGET, CLOSURE_RULE_AND_TAB, CLOSURE_RULE_AND_CONTAINER_CLASS } from 'freshservice/constants/widgets-sidebar/problems/details';
import { triggerScrollToTabContainer, attachStickyStatusEventCb, handleStickyEvent } from 'freshservice/utils/tcpr/common';
import { applyHiddenTabs, resetHiddenTabs } from 'freshservice/utils/business-rule-executor';

import { generateAssociationsConfig, generateAssociationsPermissions, fieldsCopyFromParent } from 'freshservice/constants/problems/associations';
import { JIRA } from 'freshservice/constants/widgets-sidebar/common';

/**
 * @class ModuleProblemsDetailsComponent
 * @extends Component
 */
export default class ModuleProblemsDetailsComponent extends Component {
	@service intl;
	@service store;
	@service moment;
	@service router;
	@service currentUser;
	@service agentsGroups;
	@service flashMessages;
	@service widgetsSidebar;
	@service propertyForm;
	@service currentAccount;
	@service nativeIntegration;
	@service entityAssociations;
	@service ('problems') problemsService;
	@service('appLoaded') appLoadedService;
	@service('module-fields') moduleFieldsService;
	@service('keyboard-shortcuts.pcr-details') pcrDetailsShortcutsService; // Used with in time-entries (list). Resetting has to be taken care in this parent component.
	@service('project') projectService;

	@tracked tabs = [];
	@tracked openEditorType;
	@tracked associatedModulesList = A([]);
	// to be consumed by internal association components
	@tracked associationCallbacks = {};
	@tracked isFormFieldsLoading = true;
	@tracked stickySeparatorClassName = '';
	@tracked hiddenTabs = {};
	@tracked shortcutTracker = {
		notes: false,
		tasks: false
	}

	responsiveTabConfig = RESPONSIVE_TAB_NAV_CONFIG;
	modulePlural = MODULE_CONFIG.modulePlural;
	iconName = 'problems';
	problemListViewLegacyUrl = MODULE_URLS.problems;

	moduleConfig = {
		module: MODULE_CONFIG.module,
		excludedFields: PROBLEM_EXCLUDED_FIELDS,
		fieldsMap: PROBLEM_DETAILS_FIELDS_MAP,
		fieldConfig: translatePaths(PROBLEM_DETAILS_FIELD_CONFIG, this.intl),
		allowRenderLikeSIC: false,
		editable: this.permissions.canEdit
	};
	childReferences = {};

    get breadcrumbs() {
		return  [
			{
			  title: this.intl.t("fs.modules.problems"),
			  testId: 'module-problems-title',
			  linkToPjax: {
				transitionTo: {
				  name: "problems.view.index",
				},
			  },
			},
			{
				title: this.problemHumanDisplayId,
				testId: 'module-problems-details-title'
			}
		];
	}

	get detailsPageTitle() {
		return `[#${this.model.id}] ${this.model.subject}`;
	}

	get model() {
		return this.args.model;
	}

	get problemHumanDisplayId() {
		return `#${this.model.humanDisplayId}`;
	}

	get jiraAppInstalled() {
		return this.nativeIntegration.isAppInstalled(JIRA);
	}

	get modelState() {
		return {
			isDeleted: this.model.deleted,
			isClosed: this.model.currentStatus === PROBLEM_STATUS_ID_BY_VALUE['CLOSED']
		};
	}

	get canViewTimeEntries() {
		const hasTimeTrackingFeature = this.currentAccount.hasTimeTrackingFeature;
		const isInvalidEntity = this.modelState.isDeleted; // hide accordion for deleted problem
		const hasViewScope = this.currentUser.hasScopedAbilities(['view_time_entries'], this.model);

		return hasTimeTrackingFeature && !isInvalidEntity && hasViewScope;
	}

	get taskPermissions() {
		return {
			manageTasks: this.currentUser.hasScopedAbilities(['manage_problem_tasks'], this.model),
			editDependency: this.currentUser.hasScopedAbilities(['edit_problem_tasks_dependency'], this.model),
			reorder: this.currentUser.hasScopedAbilities(['reorder_problem_tasks'], this.model),
		};
	}

	get closedEntity() {
		return this.modelState.isClosed;
	}

	get permissions() {
		const canCreate = this.currentUser.hasAbility('create_problems');
		const canEdit = this.currentUser.hasAbility('edit_problems');
		const canDelete = this.currentUser.hasAbility('delete_problems');
		const canView = this.currentUser.hasAbility('view_problems');
		const canViewSolutions = this.currentUser.hasScopedAbilities(['view_solutions'], this.model);
		const canEditSolutions = this.currentUser.hasScopedAbilities(['publish_solution'], this.model);
		const scopedEdit = this.currentUser.hasScopedAbilities(['edit_problems'], this.model);
		const scopedMove = this.currentUser.hasScopedAbilities(['move_problems'], this.model);
		const scopedDelete = this.currentUser.hasScopedAbilities(['delete_problems'], this.model);
		const manageTasks = !this.closedEntity && this.taskPermissions.manageTasks;

		return {
			canEdit: scopedEdit,
			canDelete: scopedDelete,
			canMove: scopedMove,
			notes: {
				create: canCreate,
				edit: scopedEdit,
				delete: canDelete,
				attachments: {
					create: canCreate || canEdit,
					// once note is saved, if note is not saved. No permission is required.
					delete: canEdit
				}
			},
			assets: {
				create: scopedEdit,
				edit: scopedEdit,
				delete: scopedEdit,
				show: canView,
			},
			tasks: {
				create: manageTasks,
				edit: manageTasks,
				delete: manageTasks,
				show: canCreate || canEdit || canDelete,
				editDependency: manageTasks && this.taskPermissions.editDependency,
				reorder: manageTasks && this.taskPermissions.reorder
			},
			solutions: {
				show: canEdit && canViewSolutions,
				edit: canEditSolutions
			},
			timeEntries: { // show & edit permissions are same as tickets
				show: this.canViewTimeEntries,
				edit: scopedEdit && this.canEditTimeEntries,

				// Currently action btns in TE card are not disabled in any case in 'Problems',
				// unlike in 'Tickets' where btns are converted into 'View Details' when model.archived=true
				disableActions: false
			}
		};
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
			isSolutionSectionLoading: this.fetchProblemSolutions.isRunning,
			isAnalysisSectionLoading: this.fetchPlanningFields.isRunning
		}
	}

	constructor() {
		super(...arguments);
		this.setTrackerForShortcut();
		this.fetchProblemTabs.perform();
		this.fetchPlanningFields.perform();
		this.fetchProblemSolutions.perform();
		this.appLoadedService.addHandler(this.initializeThirdPartyAPI);

		this.pcrDetailsShortcutsService.context = {
			addNote: () => this.permissions.notes.create && this.openFormModal('notes'),
			addTask: () => this.permissions.tasks.create && this.openFormModal('tasks'),
		};

		next(() => this.attachStickyStatusEvent());
	}

	setTrackerForShortcut() {
		let params = this.router.currentRoute?.queryParams;
		let type = params?.current_tab;
		let hasPermission = (type === 'notes' && this.permissions.notes.create) || (type === 'tasks' && this.permissions.tasks.create);
		if(hasPermission && (params?.source_page === 'list') && type) {
			this.shortcutTracker[type] = true;
		}
	}

	attachStickyStatusEvent() {
		const showSeparatorCb = () => (this.stickySeparatorClassName = 'show-separator');
		attachStickyStatusEventCb(this.moduleConfig.module, showSeparatorCb);
	}

	detachStickyStatusEvent() {
		handleStickyEvent(false);
	}

	@action
	afterSubmitCallback() {
		// after submit of property form, the associations data will be refetched, in case of
		// SR to INC or vice versa, some of the associations needs to be refetched or if the scope of
		// associations changes if group/agent has changed
		this.entityAssociations.reset('problem');
	}

	@action
	onFieldChangeCallback(model, property) {
		if(property === 'groupId') {
			this.entityAssociations.reset('problem');
		}
	}

	@action
	canEditTimeEntries(timeEntryModel) {
		return (
			this.currentUser.hasScopedAbilities(['edit_time_entries'], this.model) ||
			(this.currentUser.hasScopedAbilities(['view_time_entries'], this.model) && (timeEntryModel.agentId == this.currentUser.userId))
		);
	}

	@(task(function * () {
		yield this.store.findAll(`${this.moduleConfig.module}-planning-field`, {
			adapterOptions: {
				moduleId: this.model.id
			}
		}).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		});
	}).drop()) fetchPlanningFields;

	@(task(function * () {
		let response = yield this.model.fetchSolutions().catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		});

		if (response) {
			this.store.pushPayload({
				'problem': {
					'id': this.model.id, 'articles': response.articles
				}
			});
		}

	}).drop()) fetchProblemSolutions;

	@(task(function * () {
		let response = yield this.model.fetchTabs().catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		});

		if (response) {
			this.tabs = [...DEFAULT_TABS, ...response];
			this.associatedModulesList = this.tabs?.map(({ associated_modules }) => associated_modules)?.flat()?.without?.(undefined) || A([]);

			// Check if any tab needs to be hidden (via BR)
			this.applyHiddenTabs();
		}
	}).drop()) fetchProblemTabs;

	get cardConfigs() {
		return generateAssociationsConfig({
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
		return generateAssociationsPermissions({
			parentModel: this.model,
			currentAccount: this.currentAccount,
			currentUser: this.currentUser,
			projectService: this.projectService
		});
	}

	// dynamically computed properties via additionalOptions actions
	get associationsAdditionalOptions() {
		let permissions = this.associationPermissions;

		return {
			associatedModules: this.associatedModules,
			detachAssociatedModules: this.detachAssociatedModules,
			switchToAssociationsTab: this.switchToAssociationsTab,
			showDropdown: permissions.scopedEditProblems && (permissions.viewTickets || permissions.viewChanges || permissions.hasProject),
			cardConfigs: this.cardConfigs,
			cardCount: this.cardConfigs.filter(card => card.renderAsCard).length,
			associatedModulesList: this.associatedModulesList,
			// for quick actions where callbacks will be updated
			updateAssociationDependencies: this.updateAssociationDependencies,
			fieldsCopyFromParent,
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

	get stickyTop() {
		return getStickyTopOffset();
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
			this.associatedModulesList.uniq();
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
	setChildReference(component, childReference) {
		this.childReferences[component] = childReference;
	}

	// Native integration is initialized only after hero-component of current problem tab is loaded
	// This is to improve the hero component load time
	@action
	initializeThirdPartyAPI() {
		this.nativeIntegration.fetchInstalledApplications.perform('problem');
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
		let showController = getOwner(this).lookup('controller:problems.show');
		if(showController.source_page) {
			// remove source page when landed from list page and switching to another tab from details page
			showController.set('source_page', null);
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
	onStickStateChangeCB(state) {
		stickyStateHandler(state);
	}

	@action
	addBannerListener() {
		bannerListener();
	}

	@action
	afterFieldsFetchedCallback() {
		this.isFormFieldsLoading = false;
	}

	// TODO: Add respective closure rule actions after the respective stories are done. PR #16983
	@action
	closureRuleNavigation(closure_code) {
		const targetTab = CLOSURE_RULE_AND_TAB[closure_code];
		if (targetTab) {
			if (this.currentTabName !== targetTab) {
				this.updateTabPaneFn(targetTab);
			}
			next(() => triggerScrollToTabContainer(CLOSURE_RULE_AND_CONTAINER_CLASS[closure_code]));
		} else if (CLOSURE_RULE_AND_WIDGET[closure_code]) {
			this.widgetsSidebar.triggerWidgetIcon({ widgetId: CLOSURE_RULE_AND_WIDGET[closure_code], isAccordion: true });
		}
	}

	@action
	moduleBasedFieldConfig(schema) {
		let dueByField = schema.fields.findBy('name', 'due_by');
		dueByField && set(dueByField, 'fieldOptions.minDate', this.moment.moment(this.model.createdAt).hour(0).minute(0).second(0));
	}

	@action
	applyHiddenTabs() {
		this.hiddenTabs = applyHiddenTabs(this.model);
	}

	@action
	redirectCB() {
		this.router.transitionTo('problems.view');
	}

	@action
	refreshModel() {
		getOwner(this).lookup(`route:${this.modulePlural}.show`).refresh();
	}

	// This can be removed once this component inherits TCPRDetailsComponent.
	// Use this action to traverse to another model from exiting show page.
	@action
	reRouteModel(modelDisplayId) {
		this.router.transitionTo(`${this.modulePlural}.show`, modelDisplayId);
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
