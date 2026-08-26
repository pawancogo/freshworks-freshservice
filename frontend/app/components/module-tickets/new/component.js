import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';

import { action } from '@ember/object';
import { inject as service } from '@ember/service';

import { MODULE_URLS } from 'freshservice/utils/common';
import AllyUtils from 'freshservice/utils/ally-utils';
import { MODULE_CONFIG } from 'freshservice/constants/tickets/module-config';
import {
	TICKET_EXCLUDED_FIELDS,
	TICKET_DEFAULT_SELECTED_OPTIONS,
	NEW_TICKET_FIELDS_MAP
} from 'freshservice/constants/tickets/new-ticket';
import { reads } from 'macro-decorators';

import { NEW_TICKET_FILED_CONFIG } from 'freshservice/constants/common/form-field-configs/new-entity/ticket';
import { APPLICATION_WIDGET_ICON } from 'freshservice/constants/widgets-sidebar/tickets/common';
import { DEFAULT_WIDGET_ICONS, RELATED_ARTICLES_WIDGET_ID } from 'freshservice/constants/widgets-sidebar/tickets/new-ticket';
import { MAJOR_INCIDENT } from 'freshservice/constants/app-constants';
import { PRIMARY_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';

export default class ModuleTicketsNewComponent extends Component {
	moduleConfig = {
		module: MODULE_CONFIG.module,
		excludedFields: TICKET_EXCLUDED_FIELDS,
		defaultSelectedOptions: TICKET_DEFAULT_SELECTED_OPTIONS,
		listView: 'tickets.view',
		detailsView: 'tickets.show.index',
		fieldsMap: NEW_TICKET_FIELDS_MAP,
		fieldConfig: NEW_TICKET_FILED_CONFIG,
		uniqueId: 'create-new-ticket',
		enableTemplate: this.currentUser.hasAbility('manage_tickets') && !this.args.majorIncidentModule,
		allowRenderLikeSIC: false,
		subModule: this.args.majorIncidentModule ? MAJOR_INCIDENT : null,
		userHasViewPrivilege: this.currentUser.hasAbility('manage_tickets'),
		hasEmberListEnabled: true,
		hasEmberShowEnabled: true,
        breadcrumb: this.args.majorIncidentModule ? 'fs.common.breadcrumbs.major_incident' : this.currentAccount.isEsmCloudType ? 'fs.common.breadcrumbs.ticket' : 'fs.common.breadcrumbs.incident',
		formTitle: this.args.majorIncidentModule ? 'fs.tickets.new_major_incident' : this.currentAccount.isEsmCloudType ? 'fs.tickets.new_ticket' : 'fs.tickets.new_incident',
		privilegeName: 'manage_tickets'
	};

	applicationWidgetIcon = APPLICATION_WIDGET_ICON;
	defaultWidgetIcons = DEFAULT_WIDGET_ICONS;
	defaultSelectedWidget = 'related-articles';

	@tracked emptySubject = true;
	@tracked solutionArticles = [];
	@tracked totalEntries = 0;
	@tracked searchTerm = '';
	@tracked hasAppsList = false;
	@tracked isLoading = true;
	@tracked selectedTemplateId = null;
	@tracked selectedWorkspaceId;
	@tracked loadWidgetsApps = false;

	@service router;
	@service currentUser;
	@service currentAccount;
	@service widgetsSidebar;
	@service marketplaceAdapter;
    @service intl;
	@service('tickets') ticketsService;
	@service('appLoaded') appLoadedService;
	@service('eager-rts-details-nav') eagerRtsDetailsNavService;

    get breadcrumbs() {
		return  [
			{
			  title: this.intl.t("fs.modules.Tickets"),
			  testId: 'tickets-title',
			  linkToPjax: {
				transitionTo: {
				  name: "tickets.view.index",
				},
			  },
			},
			{
				title: this.intl.t(this.moduleConfig.breadcrumb),
				testId: 'tickets-breadcrumb'
			}
		];
	}

	get defaultWorkspaceId() {
		return this.currentAccount.isMultiWorkspaceMode ? null : PRIMARY_WORKSPACE_DISPLAY_ID;
	}

	constructor() {
		super(...arguments);
		this.appLoadedService.addHandler(this.initializeMarketplaceManager);
		this.selectedWorkspaceId = this.defaultWorkspaceId;
	}

	/**
	 * When New form template change, need to trigger background and sidebar mkp apps again, so they can update new form based on mkp app code.
	 * When workspace level app installation is enabled, need to update selected workspace so it triggers the mkp apps to reload.
	 */
	@action
	onTicketTemplateChangeCallback(templateSelectionData) {
		const {
			entityData,
			templateId
		} = templateSelectionData;
		
		if (this.currentAccount.workspace_level_app_installation_enabled) {
			if (this.selectedTemplateId !== templateId) {
				this.selectedTemplateId = templateId;
				this.handleWorkspaceChange(entityData?.workspaceId || this.defaultWorkspaceId);
			}
		} else {
			this.initializeMarketplaceManager();
		}
	}

	@action
	async initializeMarketplaceManager() {
		AllyUtils.focusToElement('.form-title');
		this.isLoading = true;
		await this.marketplaceAdapter.initializeMarketplaceManager({ page: "newTicket" });

		let apps = await this.marketplaceAdapter.getApps({ location: 'new_ticket_sidebar' });
		this.hasAppsList = apps.length > 0;
		this.isLoading = false;
	}

	@action
	solutionArticleSuggestionsCallback(response, searchTerm) {
		this.solutionArticles = response.results;
		this.totalEntries = response.total_entries;
		this.emptySubject = searchTerm?.trim().length < 2;
		this.searchTerm = searchTerm;

		if (this.hasAppsList) {
			this.widgetsSidebar.scrollToWidget(RELATED_ARTICLES_WIDGET_ID, true);
		}
	}

	@action
	onFormLoadCallback() {
		this.eagerRtsDetailsNavService.initialize('ticket');
	}

	@action
	onWorkspaceChange(workspaceId) {
		if (this.currentAccount.workspace_level_app_installation_enabled && this.selectedWorkspaceId !== workspaceId) {
			this.handleWorkspaceChange(workspaceId);
		}
	}

	@action
	reloadWidgetApps(shouldLoadWidgetsAppps) {
		if (this.currentAccount.workspace_level_app_installation_enabled) {
			this.loadWidgetsApps = shouldLoadWidgetsAppps;
		}
	}

	handleWorkspaceChange(workspaceId) {
		this.selectedWorkspaceId = workspaceId;
		this.loadWidgetsApps = false;
	}

	willDestroy() {
		super.willDestroy(...arguments);

		this.eagerRtsDetailsNavService.routeBasedDestroy('ticket');
	}
}
