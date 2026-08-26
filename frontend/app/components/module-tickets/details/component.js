// DETAILS WRAPPER COMPONENT
import Component from '@glimmer/component';

import { A } from '@ember/array';
import { tracked } from '@glimmer/tracking';
import { run } from '@ember/runloop';
import { getOwner } from '@ember/application';
import { action, set } from '@ember/object';
import { isPresent } from '@ember/utils';
import { inject as service } from '@ember/service';
import { task, all } from 'ember-concurrency';
import { reads } from "macro-decorators";
import { next } from '@ember/runloop';

import { hookDynamicBannerBasedCalc } from 'freshservice/utils/common';
import translatePaths from 'freshservice/utils/translate-path-value';
import { rollbackCustomFields } from 'freshservice/utils/rollback-custom-fields-util';
import { applyHiddenTabs, resetHiddenTabs } from 'freshservice/utils/business-rule-executor';

import { CONFIRMATION_MODAL_CONFIGS, DEFAULT_TAB,
	CHILD_TICKET, ALERT, CLOSURE_RULE_AND_TAB, CLOSURE_RULE_AND_WIDGET,
	DELETE_TICKET, DELETE_PARENT_TICKET, CLOSE_TICKET, SPAM_TICKET,
	RESPONSIVE_TAB_NAV_CONFIG, DELETE_ARCHIVED_TICKET, DELETE_STATUS_INCIDENT_TICKET, SPAM_STATUS_INCIDENT_TICKET, SPAM_WITH_STATUS_INCIDENT_TICKET, SPAM_SR_WITH_CHILD_INCIDENTS,
	DELETE_SR_WITH_CHILD_INCIDENTS, COPILOT_SDK_CONFIG
} from 'freshservice/constants/tickets/details';
import { BG_LOADABLE_TABS } from 'freshservice/constants/common/details/tabs/main';
import { MODULE_CONFIG } from 'freshservice/constants/tickets/module-config';
import { ALERT_SOURCE_ID, TICKET_SOURCE_MAPPING, TICKET_TYPE_MAPPING, TICKET_STATUS_KEY_BY_VALUE, SR_TYPES } from 'freshservice/constants/ticket';
import { TICKET_DETAILS_FIELDS_MAP, TICKET_EXCLUDED_FIELDS } from 'freshservice/constants/tickets/ticket-property';
import { TICKET_DETAILS_FIELD_CONFIG } from 'freshservice/constants/common/form-field-configs/details/ticket';
import { ONE_DAY_VALUE } from 'freshservice/constants/tickets/summary-constants';
import { APPROVAL_ID_BY_KEY } from 'freshservice/constants/common/approvals';
import { MarketplaceConstants } from 'freshservice/constants/marketplace-util';
import { FIREHYDRANT_APP_LOADING_FALLBACK_MS } from 'freshservice/constants/tickets/firehydrant';
import { isFireHydrantMarketplaceApp } from 'freshservice/utils/modules/ticket/firehydrant';
import { MAJOR_INCIDENT } from 'freshservice/constants/tickets/details';
import { parseEmailText, getStickyTopOffset } from 'freshservice/utils/common';
import { REACT_COMPONENTS_MAP } from 'freshservice/constants/react/render-component-map';

import { generateAssociationsConfig, generateAssociationsPermissions } from 'freshservice/constants/tickets/associations';

import {
	ADMIN_CONFIG_URL,
	APP_LIST,
} from 'freshservice/constants/collaboration';
import { isITWorkspaceType } from 'freshservice/utils/workspace';
import { calculateDueByDateMenuPosition } from 'freshservice/utils/sla-status';

import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';

const minSupportedScreenBreakpoint = [1024, 1154] // [minWidth, maxWidth] in px

export default class ModuleTicketDetailsShowComponent extends Component {
	@tracked tabs;
	@tracked hiddenTabs = {};
	@tracked recentlyCreatedConversation = null;
	@tracked openEditorType;
	@tracked replaceOpenedEditor;
	@tracked convoEditorExternalDataHash;
	@tracked isFormFieldsLoading = true;
	@tracked hasChildTickets;
	@tracked hasFieldsSuggestion = false;
	@tracked awsNotificationStatus = this.model.alertNotificationStatus;
	@tracked reqItemsCount = 0;
	@tracked showActionConfirmation = false;
	@tracked confirmationModalTriggerId = null;
	@tracked confirmModalActionName;
	@tracked openAddTaskFromMkp = false;
	@tracked mkpTaskDescFromOtherTabs = '';
	@tracked convoToken;
	@tracked canRetryTranslation;
	@tracked associatedModulesList = A([]);
	@tracked isScrollToHighlight = false;
	@tracked canShowResponderWidget = false;
	@tracked reloadResponders = false;
	@tracked collabChannels = [];
	@tracked isMimTicket = false;
	@tracked workspaceFieldBrState = null;
	// to be consumed by internal association components
	@tracked associationCallbacks = {};
	@tracked shortcutTracker = {
		notes: false,
		tasks: false
	}
	@tracked loadingFireHydrantApp;
	@tracked fireHydrantApp;
	// SR is parent and contains child incident or major incidents. Providing option
	// to exclude child incidents from getting spammed when parent SR is spammed
	@tracked isExcludeChildIncidents = false;
	@tracked resolutionSummaryEditorOpen = false;
	@tracked translatedSubject = null;
	@tracked isTranslationInProgress = false;
	@tracked hasTranslationError = false;
	@tracked attachmentListState = {};
	@tracked isAdvancedTimeEntryLoading = false;

	_delayFetchResponderRunLoop;
	_fireHydrantLoadingFallbackTimer;
	multipleNav;
	childReferences = {};
	moduleConfig = {
		module: MODULE_CONFIG.module,
		moduleCapitalized: MODULE_CONFIG.moduleCapitalized,
		excludedFields: TICKET_EXCLUDED_FIELDS,
		fieldsMap: TICKET_DETAILS_FIELDS_MAP,
		fieldConfig: translatePaths(TICKET_DETAILS_FIELD_CONFIG, this.intl),
		allowRenderLikeSIC: false,
		editable: !this.archivedEntity && this.editPermission
	};
	updateTabPaneFn = null;
	openFeedbackModal = false;
	surveyId = null;
	responsiveTabNavConfig = RESPONSIVE_TAB_NAV_CONFIG;
	restrictBusinessAgentAccess = this.currentUser.isBusinessAgent && !this.model.workspace?.businessWorkspace;
	refreshAttachmentListAfterBRExecute = false;
	existingAttachmentsBRState = this.model.brFieldStates?.attachment_ids?.hidden;
	existingAttachmentsId = this.model.attachments.mapBy('id');
	isInitialPageLoadBRExecuted = false;
	reactCopilotSidebarMap = REACT_COMPONENTS_MAP.tickets.copilotSidebar;
	copilotSdkConfig = COPILOT_SDK_CONFIG;

	@service intl;
	@service store;
	@service router;
	@service propertyForm;
	@service currentUser;
	@service currentAccount;
	@service marketplaceAdapter;
	@service entityAssociations;
	@service moment;
	@service('module-fields') moduleFieldsService;
	@service('sockets.ticket-details-rts') ticketDetailsRts;
	@service('keyboard-shortcuts.ticket-details') ticketDetailsShortcutsService;
	@service('appLoaded') appLoadedService;

	@service widgetsSidebar;
	@service nativeIntegration;
	@service flashMessages;
	@service conversation;
	@service fetch;
	@service('freddy.translations') freddyTranslations;
	@service('tickets') ticketsService;
	@service('project') projectService;
	@reads("currentUser.isRtl") isRtl;
	@service similarTickets;
	@service('freddy.addon') freddyAddons;
	@service('msp.time-entries') mspTimeEntries;
	@service('details-pane-manager') detailsPaneManager;

	constructor() {
		super(...arguments);
		this.setFireHydrantState({ loadingFireHydrantApp: false });
		// based on queryParam, opening relative editor
		let params = this.router.currentRoute?.queryParams;
		let editorToBeOpen = params?.editor;

		if (['reply', 'add_note', 'note', 'forward'].includes(editorToBeOpen)) {
			if (editorToBeOpen === 'add_note') editorToBeOpen = 'note';
			if (this.conversation.canOpenOrUpdateEditor(editorToBeOpen, this.model)) {
				this.openEditorType = editorToBeOpen;
			}
		}

		this.surveyId = params?.open_feedback;
		this.openFeedbackModal = this.surveyId ? true : false;
		if (this.openFeedbackModal) {
			const existingQueryParam = params ?? {};
			this.router.replaceWith('tickets.show.index', {
				queryParams: {
					...existingQueryParam,
					open_feedback: null,
				},
			});
		}

		this.setTrackerForShortcut();
		this.initRTS();

		if (this.isInvalidEntity) {
			// get parent ticket data for child tickets
			if (SR_TYPES.includes(this.model.type) && this.model.hierarchy === CHILD_TICKET.hierarchy) {
				this.getParentTicketDetails.perform();
			}
		}

		if(!this.model.isSharedWithoutModuleAccess) {
			this.getCollabConfig.perform();
		}

		this.loadTicketShowPageDependencies();
		this.appLoadedService.addHandler(this.initializeThirdPartyAPI);

		this.ticketDetailsShortcutsService.context = {
			ticketModel: this.model,
			showActivitiesToggle: () => this.updateTabPaneFn?.('activities'),
			undoAction: () => {
				const actionId = this.ticketsService.restoreRecentAction?.();
				// dismiss restored flash message
				document.querySelector(`.flash-undo-action-${actionId} .toaster__close`)?.click();
			},
			addTask: () => this.permissions.tasks.create && this.openFormModal('tasks')
		};

		// Restrict openReply/openNote/addTask/setSubmitBtnOptions mkp event for archived tickets
		if(!this.archivedEntity) {
			this.marketplaceAdapter.on(MarketplaceConstants.emitableEvents.click, this, this.initMarketplaceClickActions);
			this.marketplaceAdapter.on(MarketplaceConstants.emitableEvents.setSubmitBtnOptions, this.conversation, this.conversation.modifyHiddenSendAndSetAsOpts);
		}

		this.toggleResponderWidget();
		this.conversation.restrictBusinessAgentAccess = this.restrictBusinessAgentAccess;

		if(!this.currentAccount.hasFeature('business_rules')) {
			this.attachmentListState = { refresh: true };
		}

		if(this.isFirehydrantSource) {
			this.setFireHydrantState({ loadingFireHydrantApp: true });
			this.scheduleFireHydrantLoadingFallback();
		}

		if (this.isCopilotSidebarEnabled) {
			this.detailsPaneManager.initStates('ticket', this.model);
		}
	}

	setTrackerForShortcut() {
		let params = this.router.currentRoute?.queryParams;
		let type = params?.current_tab;
		let hasPermission = (type === 'tasks' && this.permissions.tasks.create);
		if(hasPermission && params?.source_page === 'list' && type) {
			this.shortcutTracker[params.current_tab] = true;
		}
	}

	// Native integration is initialized only after hero component of current ticket tab is loaded
	// This is to improve the hero component load time
	initializeThirdPartyAPI = () => {
		this.nativeIntegration.fetchInstalledApplications.perform('ticket');
	}

	initMarketplaceClickActions(options) {
		//Will open tasks tab from any other tab
		if(options.field === 'addTask' && this.currentTabName !== 'tasks') {
			this.openAddTaskFromMkp = true;
			this.mkpTaskDescFromOtherTabs = options.fieldValue || '';
			this.updateTabPaneFn('tasks');
		} else if (options.field === "openReply" || options.field === "openNote") {
			let actionMap = {openReply:'reply', openNote:'note'};
			let editorType = actionMap[options.field];
			if (editorType) {
				let params = {
					editorType: editorType,
					parentType: "mkpAction",
					dataHash: { data: options.fieldValue },
					replaceOpenedEditor: true
				}
				if (this.conversation.canOpenOrUpdateEditor(editorType, this.model)) {
					this.showConversationEditor(params);
				}
			}
		}
	}

	initRTS() {
		// second param (reuseExistingInstance) is true, since RTS init triggered from route itself
		this.ticketDetailsRts.initializeRTSConnection(this.model.displayId, { skipAutoRefresh: this.model.archived, reuseInstanceIfExisting: true });
		this.freddyTranslations.initRTS();

		this.router.on('routeWillChange', this.ticketDetailsRts.resetTicketDetails);
		window.addEventListener('beforeunload', this.beforeUnloadListener);
	}

	initMkpManager() {
		this.marketplaceAdapter.initializeMarketplaceManager({
			page: this.moduleConfig.module,
			context: this.model.displayId
		});
	}

	async fetchStatusPages() {
		//Enhancement : Have hasStatusPageId in workspaces obj in account to avoid calling api for ESM.
		const workspaceId = this.model.workspaceId;
		// Not using `findAll` here as it will return the fetched data as well as ember store data which will go wrong in our usecase as we are doing `?.firstObject`.
		return await this.store.query('status-page', {
			adapterOptions: { workspaceId }
		});
	}

	get actionConfirmationOptions() {
		return {
			isExcludeChildIncidents: this.isExcludeChildIncidents
        };
	}

	get options() {
		return {
			resetEditorType: this.resetEditorType,
			openEditorType: this.openEditorType
		}
	}

	get isTasksLoaded() {
		return document.querySelector('#entity-task-tab');
	}

	get model() {
		return this.args.model;
	}

	get detailsPageTitle() {
		return `[#${this.model.id}] ${this.model.subject}`;
	}

	get isOcsEnabled() {
    return this.currentAccount.hasFeature('oncall_scheduling');
  }

	get hasAgentCollision() {
		return this.currentAccount.hasFeature('collision');
	}

	get currentTabName() {
		return this.router.currentRoute?.queryParams?.['current_tab'];
	}

	get permissions() {
		let hasPermission = !this.restrictBusinessAgentAccess && !this.closedEntity && this.currentUser.hasScopedAbilities(['manage_ticket_tasks'], this.model);

		return {
			tasks: {
				create: hasPermission,
				edit: hasPermission,
				delete: hasPermission,
				show: hasPermission,
				editDependency: hasPermission && this.currentUser.hasScopedAbilities(['edit_ticket_tasks_dependency'], this.model),
				reorder: hasPermission && this.currentUser.hasScopedAbilities(['reorder_ticket_tasks'], this.model)
			},
			assets: {
				create: true,
				edit: this.editPermission,
				delete: this.deletePermission,
				show: this.viewPermission
			},
			timeEntries: {
				show: this.canViewTimeEntries,
				edit: this.canEditTimeEntries,
				disableActions: this.model.archived
			},
			impactedServices: {
				edit: this.editPermission
			}
		};
	}

	get respondersAdditionalOptions() {
		return {
			getResponders: this.fetchResponders
		}
	}

	get detailsAdditionalOptions() {
		return {
			showConversationEditor: this.showConversationEditor,
			resetConversationEditorOptions: this.resetConversationEditorOptions,
			openEditorType: this.openEditorType,
			replaceOpenedEditor: this.replaceOpenedEditor,
			convoEditorExternalDataHash: this.convoEditorExternalDataHash,
			updateReqItemsCount: this.updateReqItemsCount,
			recentlyCreatedConversation: this.recentlyCreatedConversation,
			updateConversationList: this.updateConversationList,
			closureRuleNavigation: this.closureRuleNavigation,
		};
	}

	get associationPermissions() {
		return generateAssociationsPermissions({
			parentModel: this.model,
			currentAccount: this.currentAccount,
			currentUser: this.currentUser,
			projectService: this.projectService
		});
	}

	get cardConfigs() {
		return generateAssociationsConfig({
			intl: this.intl,
			parentModel: this.model,
			permissions: this.associationPermissions,
			moment: this.moment,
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
			showDropdown: (permissions.hasPO || permissions.hasProject || permissions.hasAItilModule) && this.editPermission && !this.archivedEntity,
			cardConfigs: this.restrictBusinessAgentAccess ? [] : this.cardConfigs,
			cardCount: this.restrictBusinessAgentAccess ? 0 : this.cardConfigs.filter(card => card.renderAsCard).length,
			associatedModulesList: this.associatedModulesList,
			// for quick actions where callbacks will be updated
			updateAssociationDependencies: this.updateAssociationDependencies
		};
	}

	get related_ticketsAdditionalOptions() {
		return {
			associationCallbacks: this.associationCallbacks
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

	get tasksAdditionalOptions() {
		return {
			openAddTaskFromMkp: this.openAddTaskFromMkp,
			mkpTaskDescFromOtherTabs: this.mkpTaskDescFromOtherTabs
		};
	}

	get resolution_notesAdditionalOptions() {
		return {
			editorOpen: this.resolutionSummaryEditorOpen,
			resetEditorOpen: () => {
				// eslint-disable-next-line ember/no-side-effects
				this.resolutionSummaryEditorOpen = false
			}
		};
	}

	get notificationOptions() {
		return {
			'approvals': {
				pendingNotification: this.hasSelfApproval
			},
			'resolution_notes': {
				pendingNotification: this.hasResSummaryByOtherUser
			},
		}
	}

	get hasStatusPageIncident() {
		if ((this.closedEntity || this.resolvedEntity) && !this.model.statusPageRefId) {
			return false;
		}
		return this.model.statusPageRefId || this.currentUser.hasAbility('manage_status_page_incidents', this.model.workspaceId);
	}

	get isInvalidEntity() {
		return this.model.spam || this.model.deleted;
	}

	get showCollabWidget() {
		return this.collabChannels?.length && !(this.model.deleted || this.model.archived);
	}

	get isChecklistEnabled() {
		return this.args.model.isServiceRequest && this.currentAccount.hasTempFeature('esm_agent_checklist');
	}
	
	get isFirehydrantSource() {
		return this.model.isFirehydrantSource ?? false;
	}

	/**
	 * Gates the FH sidebar rail icon and the Firehydrant widget panel
	 */
	get canShowFireHydrantWidget() {
		return this.isFirehydrantSource && (this.loadingFireHydrantApp || this.fireHydrantApp);
	}

	get showPostIncidentReportWidget() {
		if(this.currentAccount.hasFeature('major_incident') && !this.model.isActive && this.model.isMajorIncident) {
			if(!this.model.postIncidentReportId) {
				const workspaceId = this.model.workspaceId;
				return this.currentUser.hasAbility('create_post_incident_report', workspaceId);
			}
			return true;
		}
		return false
	}

	get showExperienceScoreCardWidget() {
		return this.currentAccount.hasTempFeature('itsm_ticket_xla_policy') && this.model.xlaPolicyId;
	}

	get emailFailureNotifcation() {
		return this.args.model.isIncident && this.args.model.emailFailure;
	}

	get canShowTicketListBreadcrumb() {
		// show the ticket.view/list breadcrumb link only if user has ability to manage_tickets
		// for shared-ticket, user can / can't have access to ticket, but ticket can be shared to them
		return this.currentUser.hasAbility('manage_tickets');
	}

	get bgLoadTabs() {
		return BG_LOADABLE_TABS[this.moduleConfig.module] || [];
	}

	get subjectText() {
		return (this.freddyTranslations.liveTranslateOn && this.translatedSubject) ? this.translatedSubject : this.model.subject;
	}

	get stickyTop() {
		return getStickyTopOffset();
	}

    get breadcrumbs() {
		if (this.canShowTicketListBreadcrumb) {
			return  [
				{
					title: this.intl.t("fs.modules.Tickets"),
					testId: "ticket-details-title",
					linkToPjax: {
						transitionTo: {
							name: "tickets.view.index"
						}
					}
				},
				{
					title: this.ticketHumanDisplayId,
					testId: "ticket-human-display-id"
				}
			];
		}
		return [{
			title: this.ticketHumanDisplayId,
			testId: "ticket-human-display-id"
		}]
	}

	@extendForMSP(EXTENSION_TYPE.PARENT)
	get showAdvancedTimeTracking() {
		return false;
	}

	// Returns the index of the 'status_page' tab if statusPageRefId exists (status page is linked),
	// otherwise defaults to index 0 (first tab).
	get activeCollabTabIndex() {
		const statusPageIndex = this.collabChannels.findIndex(
			(channel) => channel.key === 'status_page'
		);

		return this.model?.statusPageRefId && statusPageIndex !== -1 ? statusPageIndex : 0;
	}

	get isCopilotSidebarEnabled() {
		return this.currentUser.isCopilotSidebarEnabled(this.model);
	}

	@extendForMSP(EXTENSION_TYPE.PARENT)
	@action
	syncWorkableStatusAndAutoTimer() {}

	@extendForMSP(EXTENSION_TYPE.PARENT)
	@action
	syncWorkableStatus() {}

	@action
	toggleExcludeChildIncidentCheckbox() {
		this.isExcludeChildIncidents = !this.isExcludeChildIncidents;
	}

	@action
	afterSubmitCallback() {
		// after submit of property form, the associations data will be refetched, in case of
		// SR to INC or vice versa, some of the associations needs to be refetched or if the scope of
		// associations changes if group/agent has changed
		this.entityAssociations.reset('ticket');

		// update parent workable status and autoStartTimer state to refresh react advanced time entry widget
		if (this.showAdvancedTimeTracking) {
			this.syncWorkableStatusAndAutoTimer();
		}
	}

	@action
	onFieldChangeCallback(model, property) {
		if(property === 'type' || property === 'groupId') {
			this.entityAssociations.reset('ticket');
		}
	}

	@action
	resetEditorType() {
		this.openEditorType = null;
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
	resetControllerParams() {
		let showController = getOwner(this).lookup('controller:tickets.show.index');
		if(showController.source_page) {
			// remove source page when landed from list page and switching to another tab from details page
			showController.set('source_page', null);
		}
	}

	@action
	performActivityTransition(type, id){
		switch(type) {
			case 'email_communications':
				this.showCollabCommunication('email' ,id);
		}
	}

	@action
	showCollabCommunication (type, id) {
		let collabChannel= this.collabChannels.find(collabChannel => collabChannel.key === type)
		if(collabChannel) {
			set(collabChannel, 'showCommunicationId', id); // TODO [FS-141712]: Need to add/set the showCommunicationId inside the additionalInfo(channel.additionalInf).
		}
	}

	@action
	openFormModal(type) {
		this.resetControllerParams();
		this.switchTab(type);
		if(type === 'tasks' && !this.isTasksLoaded) {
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
	additionalOptions(tabName) {
		return this[`${tabName}AdditionalOptions`];
	}

	@action
	updateAssociationDependencies(data) {
		this.associationCallbacks = data.callbacks;
	}

	@(task(function* () {
		const additionalData = yield this.ticketsService.getResponders.perform(this.model.displayId, this.model.workspaceId);
		set(this.model, 'additionalData', additionalData);
		this.toggleResponderWidget();
  }).drop()) loadResponders;

	@(task(function * () {
		let response = yield this.model.fetchTabs();
		if(this.model.isServiceRequest) {
			this.reqItemsCount = response.filter((tab) => tab.name === 'requested_items')[0]?.count || 0;
			response = response.filter((tab) => tab.name !== 'requested_items');
		} else {
			// Reset during reloading after ticket type change is done.
			this.reqItemsCount && (this.reqItemsCount = 0);
		}
		this.tabs = [...DEFAULT_TAB, ...response];

		this.associatedModulesList = this.tabs?.map(({associated_modules}) => associated_modules)?.flat()?.without?.(undefined) || A([]);

		run.next(() => {
			if(isPresent(this.model.hideAssetTabforBR) || isPresent(this.model.hideTaskTabforBR)) {
				this.applyHiddenTabs();
			}
		})
	}).drop()) fetchTicketTabs;

	@(task(function* () {
		yield this.model.parentTicket()
			.then((response) => {
				this.parentTicketDetails = response.parent_ticket;
			})
	}).drop()) getParentTicketDetails;

	@(task(function* () {
		const configApiCalls = [this.fetch.request(ADMIN_CONFIG_URL)];

		if ((this.model.isIncident || this.model.isMajorIncident)
			&& isITWorkspaceType(this.model.workspace)
			&& this.currentAccount.hasFeature('status_page')
			&& this.viewPermission && this.hasStatusPageIncident
		) {
			configApiCalls.push(this.fetchStatusPages());
		}

		const [channelConfigs, statusPages] = yield all(configApiCalls);
		const activeChannels = [];
		APP_LIST
			.forEach(channel => {
				switch (channel.key) {
					case 'email':
						if (this.model.isMajorIncident && this.currentUser.hasAbility('manage_tickets') && this.currentAccount.hasFeature('major_incident') && !this.currentUser.isBusinessAgent) {
							activeChannels.push(channel)
						}
						break;
					case 'ms_teams':
					case 'slack':
						if (channelConfigs.config?.[channel.key]?.installation_status && channelConfigs.config?.[channel.key].enabled && (!channel.tempFeature || this.currentAccount.hasTempFeature(channel.tempFeature))) {
							activeChannels.push({ ...channel, additionalInfo: channelConfigs.config[channel.key]});
						}
						break;
					case 'zoom':
						if (channelConfigs.config?.zoom?.enabled && this.currentAccount.hasTempFeature('zoom_integration') && this.currentAccount.installedApps?.zoom && (this.model.isMajorIncident || this.model.isIncident) && !this.currentUser.isBusinessAgent) {
							activeChannels.push(channel);
						}
						break;
					case 'status_page':
						if (statusPages?.length) {
							channel.additionalInfo = { statusPages }
							activeChannels.push(channel);
						}
						break;
				}
			});
		this.collabChannels = activeChannels;
	}))
	getCollabConfig;

	get hasSelfApproval() {
		let approval = this.store.peekAll('approval')
			.filter(approval => (approval.ticketId == this.args.model.displayId &&
				approval.memberId === this.currentUser.userId &&
				approval.status?.id === APPROVAL_ID_BY_KEY['requested']))?.[0];
		return approval ? true : false;
	}

	get hasResSummaryByOtherUser() {
		if (this.model.resolutionNotes?.user) {
			return this.model.resolutionNotes?.user?.id !== this.currentUser.userId;
		}
		return false;
	}

	get ticketSourceMapping() {
		return TICKET_SOURCE_MAPPING;
	}

	get canViewTimeEntries() {
		const hasTimeTrackingFeature = this.currentAccount.hasTimeTrackingFeature;
		const canViewTimeEntries = this.currentUser.hasScopedAbilities(['view_time_entries'], this.model);

		return hasTimeTrackingFeature && !this.isInvalidEntity && canViewTimeEntries;
	}

	get closedEntity() {
		return this.model.currentStatus === TICKET_STATUS_KEY_BY_VALUE["CLOSED"];
	}

	get resolvedEntity() {
		return this.model.currentStatus === TICKET_STATUS_KEY_BY_VALUE["RESOLVED"];
	}

	get archivedEntity() {
		return this.model.archived;
	}

	get isAlertType() {
		return this.model.currentType === ALERT;
	}

	get isAlertSource() {
		return this.model.currentSource === ALERT_SOURCE_ID;
	}

	get ticketType() {
		return TICKET_TYPE_MAPPING[this.model.currentType]?.type;
	}

	get createdWithinLast24Hours() {
		return this.model.createdAt > (new Date().getTime() - ONE_DAY_VALUE);
	}

	get iconName() {
		return ( TICKET_TYPE_MAPPING[this.model.currentType] ||
			(this.model.hasRequestedItems && TICKET_TYPE_MAPPING["Service Request"])
			|| TICKET_TYPE_MAPPING["Incident"] )?.icon
	}

	get ticketHumanDisplayId() {
		return `#${this.model.humanDisplayId}`;
	}

	get editPermission() {
		return this.currentUser.hasScopedAbilities(['edit_ticket_properties'], this.model);
	}

	get viewPermission() {
		return this.currentUser.hasScopedAbilities(['manage_tickets'], this.model);
	}

	get deletePermission() {
		return this.currentUser.hasScopedAbilities(['delete_ticket'], this.model)
	}

	/* Post downgrade(if MI feature is not present) we are restricting to restore MI ticket and hence adding condition
	(this.model.currentType !== MAJOR_INCIDENT || this.currentAccount.hasFeature('major_incident')) to hide the restore button. */

	get canRestore() {
		return this.deletePermission && (this.model.currentType !== MAJOR_INCIDENT || this.currentAccount.hasFeature('major_incident'));
	}

	get hasTFSEnabled() {
		return this.currentAccount.isTfsEnabled && (this.currentAccount.skipFreddyAddonCheck || ((this.currentAccount.isFreddyCopilotEnabled || this.currentAccount.hasFreddyMigrationEnterpriseAddon) && this.currentUser.hasScopedAbilities(['ticket_field_suggester'], this.model)));
	}

	get confirmModalActionHash() {
		return CONFIRMATION_MODAL_CONFIGS[this.confirmModalActionName];
	}

	get isResponderPrivilegeActive() {
		return this.currentUser.hasScopedAbilities(['notify_oncall_responders'], this.model);
	}

	get ticketTypeCheck() {
		return (this.model.isIncident || this.model.isMajorIncident);
	}

	get toEmails() {
		return this.model.toEmails?.map(parseEmailText);
	}

	get allCcEmails() {
		let ticketCcEmails = this.model.ticketCcEmails?.map(parseEmailText);
		let droppedCcEmails = this.model.droppedCcEmails?.map(parseEmailText);

		if (droppedCcEmails?.length) {
			droppedCcEmails = droppedCcEmails.map((email) => `<del>${email}</del>`);
			ticketCcEmails = ticketCcEmails.concat(droppedCcEmails);
		}

		return ticketCcEmails ? ticketCcEmails.join(', ') : '';
	}

	/**
	 * Updates FireHydrant marketplace app and loading flags for the sidebar widget.
	 * When loading becomes false, clears the stuck-loading timeout so it cannot fire afterward.
	 */
	setFireHydrantState({ fireHydrantApp, loadingFireHydrantApp } = {
		fireHydrantApp: null,
		loadingFireHydrantApp: false
	}) {
		this.fireHydrantApp = fireHydrantApp;
		this.loadingFireHydrantApp = loadingFireHydrantApp;
		if (!this.loadingFireHydrantApp) {
			run.cancel(this._fireHydrantLoadingFallbackTimer);
			this._fireHydrantLoadingFallbackTimer = null;
		}
	}

	/**
	 * Schedules clearing stuck loading if `transformTicketSidebarApps` never runs (e.g. AppList callback not invoked).
	 */
	scheduleFireHydrantLoadingFallback() {
		run.cancel(this._fireHydrantLoadingFallbackTimer);
		this._fireHydrantLoadingFallbackTimer = run.later(() => {
			this._fireHydrantLoadingFallbackTimer = null;
			/* istanbul ignore if -- willDestroy cancels this timer; defensive if a race still fires the callback */
			if (this.isDestroying || this.isDestroyed) {
				return;
			}
			if (this.loadingFireHydrantApp && !this.fireHydrantApp) {
				this.setFireHydrantState({ fireHydrantApp: null, loadingFireHydrantApp: false });
			}
		}, FIREHYDRANT_APP_LOADING_FALLBACK_MS);
	}

	/**
	 * Removes the FireHydrant app from the sidebar list for custom placement or don't render if Ticket's source is not FireHydrant
	 * updates @fireHydrantApp and loading.
	 * @param {object[]} apps
	 * @returns {object[]} Apps to show in Marketplace::AppList
	 */
	@action
	transformTicketSidebarApps(apps) {
		let fireHydrantApp = null;
		const updatedApps = apps.reduce((acc, app) => {
			if (isFireHydrantMarketplaceApp(app)) {
				fireHydrantApp = app;
			} else {
				acc.push(app);
			}
			return acc;
		}, []);

		this.setFireHydrantState({
			fireHydrantApp: this.isFirehydrantSource ? fireHydrantApp : null,
			loadingFireHydrantApp: false
		});

		return updatedApps;
	}

	@action
	canEditTimeEntries(timeEntryModel) {
		return (
			this.currentUser.hasScopedAbilities(['edit_time_entries'], this.model) ||
			(this.currentUser.hasScopedAbilities(['view_time_entries'], this.model) && (timeEntryModel.agentId == this.currentUser.userId))
		);
	}

	@action
	toggleResponderWidget() {
		this.canShowResponderWidget = this.isResponderPrivilegeActive && this.isOcsEnabled && this.ticketTypeCheck && this.model.isOncall;
		if(this.reloadResponders && this.currentTabName === 'responders') {
			this.reloadResponders = false;
			this._delayFetchResponderRunLoop = run.later((() => {
				this.loadResponders.perform();
			}), 1000);
		}
	}

	@action
	applyHiddenTabs() {
		this.hiddenTabs = applyHiddenTabs(this.model);
	}

	/**
		 * params contains following parameters
		 * editorType - Editor to open - reply/forward/add note
		 * parentType - Type of data needs to be inserted - solutions/canned response/similar incident etc.,
		 * data - data to be inserted
		 * type - kind of data - content/url etc.,
		 * isMLSuggested - is data to be inserted is suggested by freddy
		 */
	@action
	showConversationEditor(params) {
		// If the current tab agent is not in DETAILS tab,
		// update active tab before opening conversation editors.
		this.switchToDetailsTab();
		this.openEditorType = params.editorType;
		this.replaceOpenedEditor = params.replaceOpenedEditor;
		this.convoEditorExternalDataHash = params;
	}

	// Used for navigating to details tab.
	// returns true - if a tab change actually happened. false - if no tab change happened.
	@action
	switchToDetailsTab(queryParam = {}) {
		const openedTab = this.currentTabName;
		if (!openedTab || (openedTab && openedTab !== 'details')) {
			this.updateTabPaneFn?.('details',queryParam);
			if(queryParam?.highlight) this.isScrollToHighlight = true;
			return true;
		}
		return false;
	}

	@action
	resetConversationEditorOptions() {
		this.openEditorType = null;
		this.replaceOpenedEditor = null;
		this.convoEditorExternalDataHash = null;

		const existingQueryParam = this.router.currentRoute?.queryParams ?? {};
		this.router.replaceWith('tickets.show.index', {
			queryParams: {
				...existingQueryParam,
				editor: null
			}
		});
	}

	//set updateTabPaneFn to multiTabNav updateTabPane function
	@action
	setMultiTabNavFn(multiTabNavFn) {
		this.updateTabPaneFn = multiTabNavFn;
	}

	// callback used to update current SR's requested items count.
	@action
	updateReqItemsCount(count) {
		this.reqItemsCount = count;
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

	// Used for navigating to associations tab.
	@action
	switchToAssociationsTab() {
		const openedTab = this.router?.currentRoute?.queryParams?.current_tab;
		if (!openedTab || (openedTab && openedTab !== 'associations')) {
			this.updateTabPaneFn?.('associations');
		}
	}

	// Navigate to Resolution tab
	@action
	switchToResolutionTab({ editorOpen = false }) {
		const openedTab = this.router?.currentRoute?.queryParams?.current_tab;
		if (!openedTab || (openedTab && openedTab !== 'resolution_notes')) {
			this.updateTabPaneFn?.('resolution_notes');
		}
		this.resolutionSummaryEditorOpen = editorOpen;
	}

	/**
	 * Reloads ticket show base component
	 *
	 * @public
	 * @method reloadTicketShowComponent
	*/
	@action
	async reloadTicketShowComponent() {
		this.store.unloadAll('requestedItem');
		await this.loadTicketShowPageDependencies();
		this.onStickStateChangeCB();

		// when we navigate to next/prev pages or update type in properties, we set sidebar position to top.
		run.later(() => { this.widgetsSidebar.scrollToWidget("ticket-summary-widget", false); }, 300);
	}

	// Use this action to traverse to another ticket model from exiting show page.
	@action
	reRouteModel(modelDisplayId) {
		this.router.transitionTo('tickets.show.index', modelDisplayId);
	}

	@action
	fieldSuggestionCB(showSuggestions) {
		this.hasFieldsSuggestion = showSuggestions;
	}

	@action
	scrollToProperties() {
		this.widgetsSidebar.scrollToWidget("properties-widget", true);
	}

	@action
	updateAwsNotificationStatusCallback(status) {
		this.awsNotificationStatus = status;
	}

	@action
	updateConversationList(conversation) {
		this.recentlyCreatedConversation = conversation;
	}

	@action
	fetchResponders() {
		if(this.isOcsEnabled && this.ticketTypeCheck && this.model.isOncall) {
			this.loadResponders.perform();
		} else {
			set(this.model, 'additionalData', {});
		}
	}

	async loadTicketShowPageDependencies() {
		await this.fetchTicketTabs.perform();
	}

	// Use this action to refresh exiting ticket model.
	@action
	refreshModel() {
		getOwner(this).lookup("route:tickets.show.index").refresh();
	}

	@action
	beforeUnloadListener() {
		this.destroyRTS();
	}

	@action
	destroyRTS(shouldCloseSocket = true) {
		try {
			this.ticketDetailsRts.closeRTSConnection(shouldCloseSocket);
			this.router.off('routeWillChange', this.ticketDetailsRts.resetTicketDetails);
			window.removeEventListener('beforeunload', this.beforeUnloadListener);
			this.freddyTranslations.destroyRTS();
		} catch(error) {
			/* eslint-disable no-console */
			console.error("Destroy RTS ERROR:", error.message);
		}
	}

	willDestroy() {
		super.willDestroy(...arguments);
		if (this.isCopilotSidebarEnabled) {
			this.detailsPaneManager.resetPaneStates();
		}
		this.hiddenTabs = {};
		resetHiddenTabs(this.model);

		this.destroyRTS();
		this.ticketDetailsShortcutsService.disable();

		// Rollback all changed attributes in the model upon destroy.
		rollbackCustomFields(this.model);
		this.propertyForm.resetDataAfterUpdateSuccess();
		this.model.rollbackAttributes();

		if(!this.archivedEntity) {
			this.marketplaceAdapter.off(MarketplaceConstants.emitableEvents.click, this, this.initMarketplaceClickActions);
			this.marketplaceAdapter.off(MarketplaceConstants.emitableEvents.setSubmitBtnOptions, this.conversation, this.conversation.modifyHiddenSendAndSetAsOpts);
		}

		this.conversation.hiddenSendAndSetAsOpts = [];

		this.ticketsService.restoreRecentAction = null;
		run.cancel(this._delayFetchResponderRunLoop);
		run.cancel(this._fireHydrantLoadingFallbackTimer);

		this.nativeIntegration.resetIntegrationData();

		this.similarTickets.resetServiceState();

	}

	// Marketplace manager is initialized after property form load is completed
	// Since mkp apps depends on property load
	@action
	afterFieldsFetchedCallback() {
		this.isFormFieldsLoading = false;
		this.initMkpManager();

		// Handle status sync in advanced time entry widgets for msp
		if (this.showAdvancedTimeTracking) {
			this.syncWorkableStatus();
		}
	}

	@action
	openOnCallDetailsTab(){
		this.updateTabPaneFn?.('responders');
	}

	@action
  onTabSelect(oldTab, newTab) {
		const hasSimilarTickets = this.similarTickets._similarTicketSuggestionsResponse?.resolved?.length || this.similarTickets._similarTicketSuggestionsResponse?.unresolved?.length;
		if(newTab.name === 'related_tickets' && hasSimilarTickets) {
			const payload = this.freddyAddons.getTicketMetricsPayload(this.model.id, 'similar_incident_suggester', 'suggestion_shown');
			this.freddyAddons.logMetricsApi.perform({ path: '/similar_incident_suggester/click', payload });
		}
    if(newTab.name === 'responders') {
      this.fetchResponders();
    }

    this.resetControllerParams();
  }

	// Temp fix until new page sidebar layout changes is done.
	@action
	onStickStateChangeCB(state) {
		const dynamicBannerElement = document.querySelector(".dynamic-banner-container.has-content");
		const pageTitleElement = document.querySelector(".ticket-show-page .quick-actions-bar");
		const ticketStickyTab = document.querySelector('.ticket-show-page .sticky-element--sticky .ticket-tabs');
		const themeBannerElement = document.querySelector('.fs-theme-banner');

		const dynamicBannerHeight = dynamicBannerElement?.offsetHeight || 0;
		const themeBannerHeight = themeBannerElement?.offsetHeight || 0
		const pageTitleHeight = pageTitleElement?.offsetHeight || 0;

		const pageBannerHeight = dynamicBannerHeight + themeBannerHeight;

		// on small screen tabs will be 100% width, so adjusting sidebar top with that.
		let tabHeightOnSmallScreen = 0;
		if (ticketStickyTab) {
			const [minWidth, maxWidth] = minSupportedScreenBreakpoint;
			const smallScreen = window.innerWidth >= minWidth && window.innerWidth <= maxWidth;
			tabHeightOnSmallScreen = smallScreen ? ticketStickyTab?.offsetHeight: 0;
		}
		// 1. Widgets accordion pane calculation
		let widgetsSidebarEl = document.querySelector('.ticket-details-sidebar > #widgets-sidebar');

		let widgetsPanelHeightVal = pageTitleHeight + tabHeightOnSmallScreen;
		state?.isSticky && (widgetsPanelHeightVal = widgetsPanelHeightVal - pageBannerHeight);

		Object.assign(widgetsSidebarEl.style, {
			top: `${widgetsPanelHeightVal}px`,
			height: `calc(100% - ${widgetsPanelHeightVal}px)`
		});

		// 2. Widget icons pane calculation
		let widgetIconsPaneEl = document.querySelector('.ticket-details-sidebar > .tcpr-widgets-icon');

		let pageSidebarTop = pageTitleHeight + tabHeightOnSmallScreen;
		if(state?.isSticky && pageBannerHeight) {
			pageSidebarTop = pageSidebarTop - pageBannerHeight;
		}

		this.ticketsService.headerHeight = pageSidebarTop;

		if(widgetIconsPaneEl) {
			const widgetIconsPanelHeight = `calc(100% - ${pageSidebarTop}px)`;
			Object.assign(widgetIconsPaneEl.style, { top: `${pageSidebarTop}px`, height: widgetIconsPanelHeight });
		}

		//To set sidebar position it takes 0.2s to set, due to the transition time we given,
		//so we call call calculateDateMenuPosition after 0.3s in order to correctly position the Date menu picker
		run.later(() => { this.calculateDateMenuPosition(); }, 300);
	}

	@action
	closureRuleNavigation(closure_code) {
		if (CLOSURE_RULE_AND_TAB[closure_code]) {
			this.updateTabPaneFn(CLOSURE_RULE_AND_TAB[closure_code]);
		} else if (CLOSURE_RULE_AND_WIDGET[closure_code]) {
			this.widgetsSidebar.triggerWidgetIcon({ widgetId: CLOSURE_RULE_AND_WIDGET[closure_code], isAccordion: true });
		}
	}

	@action
	addBannerListener() {
		// Sidebar parent wrapper
		let pageSidebarParent = document.querySelector('.ticket-details-sidebar');
		hookDynamicBannerBasedCalc([{ el: pageSidebarParent, setElmCustomProperty: 'height' }]);

		let pageTitleElement = document.querySelector('.ticket-show-page .ticket-summary-and-actions');

		// Widgets sidebar panel
		let pageSidebarWidgetPanelEl = document.querySelector('.ticket-details-sidebar > .tcpr-widgets');
		hookDynamicBannerBasedCalc([{
			el: pageSidebarWidgetPanelEl,
			skipHeaderHeight: true,
			stickyElemQuery: '.sticky-element--sticky .ticket-tabs',
			dependencies: [{ el: pageTitleElement }],
		}]);

		// Widgets icon panel
		let pageSidebarWidgetIconsPaneEl = document.querySelector('.ticket-details-sidebar > .tcpr-widgets-icon');
		hookDynamicBannerBasedCalc([{
			el: pageSidebarWidgetIconsPaneEl,
			skipHeaderHeight: true,
			stickyElemQuery: '.sticky-element--sticky .ticket-tabs',
			dependencies: [{ el: pageTitleElement }],
		}]);
	}

	@action
	calculateDateMenuPosition(trigger) {
		return calculateDueByDateMenuPosition(trigger, this.isRtl, '.tcpr-summary-fields-wrap');
	}

	@action
	setChildReference(component, childReference) {
		this.childReferences[component] = childReference;
	}

	resetActionConfirmationOptions() {
		this.isExcludeChildIncidents = false;
	}

	@action
	toggleShowActionConfirmation(actionName, modalTriggerId = null) {
		this.confirmModalActionName = actionName;
		this.confirmationModalTriggerId = modalTriggerId;
		this.showActionConfirmation = true;

		if(actionName === SPAM_SR_WITH_CHILD_INCIDENTS || actionName === DELETE_SR_WITH_CHILD_INCIDENTS) {
			this.resetActionConfirmationOptions();
		}
	}

	@action
	redirectCB() {
		this.router.replaceWith('tickets.view');
	}

	@action
	beforeSaveCb() {
		const modelChangeAttr = this.model.changedAttributes();
		this.reloadResponders = !!modelChangeAttr.groupId?.length || !!modelChangeAttr.responderId?.length || !!modelChangeAttr.status?.length || !!modelChangeAttr.priority?.length;
	}

	/**
	 * Common callback to handle all kinds of confirmation submit actions
	 * using the saved childReferences hash.
	*/
	@action
	async confirmQuickAction() {
		switch(this.confirmModalActionName) {
			case DELETE_TICKET:
			case DELETE_STATUS_INCIDENT_TICKET:
			case DELETE_PARENT_TICKET:
			case DELETE_ARCHIVED_TICKET:
				await this.childReferences.delete?.singleDeleteAction?.();
				break;
			case DELETE_SR_WITH_CHILD_INCIDENTS:
				await this.childReferences.delete?.singleDeleteAction?.(this.actionConfirmationOptions);
				break;
			case SPAM_TICKET:
				await this.childReferences.spam?.singleSpamAction?.();
				break;
			case SPAM_SR_WITH_CHILD_INCIDENTS:
				await this.childReferences.spam?.singleSpamAction?.(this.actionConfirmationOptions);
				break;
			case SPAM_STATUS_INCIDENT_TICKET:
			case SPAM_WITH_STATUS_INCIDENT_TICKET:
				await this.childReferences.spam?.bulkSpamAction?.();
				break;
			case CLOSE_TICKET:
				await this.childReferences.close?.closeTicket?.();
				break;
			case CONFIRMATION_MODAL_CONFIGS.parent_sr_with_req_items.key:
			case CONFIRMATION_MODAL_CONFIGS.sr_with_req_items.key:
			case CONFIRMATION_MODAL_CONFIGS.parent_sr_with_req_items_alert.key:
			case CONFIRMATION_MODAL_CONFIGS.sr_with_req_items_alert.key:
			case CONFIRMATION_MODAL_CONFIGS.minor_or_major_ticket.key:
				await this.childReferences.propertyForm?.triggerPropertyUpdate?.();
				break;
		}
		this.showActionConfirmation = false;
		this.confirmationModalTriggerId = null;
	}

	@action
	setWorkspaceFieldBrState(brExecutor){
		this.workspaceFieldBrState = brExecutor.nonFormSchemaFields.workspace_id;
	}

	// lets a re-translate actually run and avoids stale header text.
	@action
	clearHeaderTranslationCache() {
		this.translatedSubject = null;
		this.hasTranslationError = false;
		this.canRetryTranslation = false;
	}

	// Once we change a from language, we hit the language detected PUT call and then proceed with transaltion. So there will be a subtle pause
	// before the translation loader is shown. This is done is done as a safe hack to immediately show the loader.
	@action
	beginTranslationLoading() {
		this.isTranslationInProgress = true;
		this.hasTranslationError = false;
		this.canRetryTranslation = false;
	}

	@action
	endTranslationLoading() {
		this.isTranslationInProgress = false;
	}

	@action
	translateTicket() {
		if(this.translatedSubject) {
			return;
		}

		this.isTranslationInProgress = true;
		this.canRetryTranslation = false;
		const translationPayload = [ this.model.subject ];
		this.freddyTranslations.translate(translationPayload, `ticket-${this.model.id}`, this.onTranslationReceive.bind(this));
		const translationType = !this.currentUser?.preferences?.auto_translate_disabled ? 'auto_translated' : 'manual_translated';
		const payload = this.freddyAddons.getTicketMetricsPayload(this.model.id, 'translator', translationType);
		this.freddyAddons.logMetricsApi.perform({ path: '/translator/click', payload });
	}

	@action
	onTranslationReceive(translation,errorCodes) {
		this.endTranslationLoading();
		if(translation.length === 0) {
			this.hasTranslationError = true;
			this.canRetryTranslation = !errorCodes.includes('VALIDATION_FAILED');
			return;
		}
		this.hasTranslationError = false;
		this.translatedSubject = translation?.[0];
	}

	// This action will be called whenever an attachment is added to or removed from the service item or conversation.
	@action
	updateAttachmentListState(refreshList, type) {
		if (refreshList) {
			const refreshState = { refresh: true };
			if(type ==='SR') {
				refreshState.refreshSRBR = true;
			}
			this.attachmentListState = refreshState;
		}
	}

	// This action will be called whenever an attachment is added or form updates are made in the ticket edit side modal.
	@action
	afterTicketEdit() {
		let refreshAttachmentList = false;
		const newAttachmentsId = this.model.attachments.mapBy('id');
		const isNewAttachmentsAdded = newAttachmentsId.length > this.existingAttachmentsId.length;
		const isAddedAttachmentModified = (newAttachmentsId.length === this.existingAttachmentsId.length) && !newAttachmentsId.every(id => this.existingAttachmentsId.includes(id));

		if (isNewAttachmentsAdded || isAddedAttachmentModified) {
			refreshAttachmentList = true;
		}
		this.existingAttachmentsId = newAttachmentsId;
		this.updateTicketAttachmentListState(false, refreshAttachmentList);
	}

	// This action will be called whenever business rules are executed, either after a ticket update or while modifying ticket properties.
	@action
	afterBRExecute() {
		const newAttachmentsBRState = this.model.brFieldStates?.attachment_ids?.hidden;
		const canRefreshAttachmentList = (this.isInitialPageLoadBRExecuted === false) || (this.existingAttachmentsBRState !== newAttachmentsBRState);
		this.updateTicketAttachmentListState(true, canRefreshAttachmentList);
		this.existingAttachmentsBRState = newAttachmentsBRState;
		this.isInitialPageLoadBRExecuted = true;
		this.childReferences.quickActions?.setAgentFieldState?.();
	}

	// This function was called after ticket update and after BR execution.
	@action
	updateTicketAttachmentListState(isCalledAfterBRExecute, canRefreshAttachmentList) {
		if(!this.model?.brExecutor && canRefreshAttachmentList) {
			// No business rules exist; reset attachmentListState to refresh the attachment list immediately
			this.attachmentListState = { refresh: true };
		} else if(!isCalledAfterBRExecute && canRefreshAttachmentList) {
			// Business rules exist, but called after ticket update, then wait for business rules to execute
			this.refreshAttachmentListAfterBRExecute = true;
		} else if(this.refreshAttachmentListAfterBRExecute || canRefreshAttachmentList) {
			// After business rules execution, check if a ticket update was made earlier.
			// If yes, refresh the attachment list. Otherwise, check the canRefreshAttachmentList, and reset attachmentListState to refresh the list accordingly.
			this.attachmentListState = { refresh: true };
			this.refreshAttachmentListAfterBRExecute = false;
		}
	}
}