import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import { reads } from 'macro-decorators';
import { LEGACY_MA_MSP_SIDE_BAR, LEGACY_SA_MSP_SIDE_BAR, LEGACY_SIDE_BAR, CUSTOM_PER_PAGE_OPTIONS, DEFAULT_PORTAL_LIST_PER_PAGE, MULTIPORTAL_SIDE_BAR, TRIAL_ACCOUNT_MAX_PORTALS } from 'freshservice/constants/admin/portal';
import { getStickyTopOffset } from 'freshservice/utils/common';

export default class AdminPortalsList extends Component {
	customPerPageCounts = CUSTOM_PER_PAGE_OPTIONS;
	legacySingleAccMspEnabled = this.currentAccount.hasFeature('msp_plugin');
	legacyMultiAccMspEnabled = this.currentAccount.hasFeature('multi_account_msp');
	stickyTop = getStickyTopOffset(64);
	isTryCodeEnabled = this.currentAccount.hasTempFeature('try_portal_designer_erm');
	itsmMultiplePortalsEnabled = this.currentAccount.hasTempFeature('esm_multiple_portals_itsm') && this.currentAccount.hasFeature('multiple_portals_itsm') && !this.legacySingleAccMspEnabled;

	// TODO: Replace with actual feature flag when ready
	showNewCreatePortalFlow = this.itsmMultiplePortalsEnabled;

	@tracked portals = this.args.model;
	@tracked page = this.meta.page;
	@tracked perPage = this.portalsService.perPage || DEFAULT_PORTAL_LIST_PER_PAGE;
	@tracked searchTerm = '';
	@tracked showCreateSlider = false;

	@reads('portals.meta') meta;
	@reads('meta.total_count') count;

	@service store;
	@service currentAccount;
	@service flashMessages;
	@service intl;
	@service('portals') portalsService;

	get breadcrumbs() {
		return [{
			title: this.intl.t("fs.portals.list.title"),
			testId: 'portals-list-title'
		}]
	}

	get isListLoading() {
		return this.loadPortals.isRunning;
	}

	get portalCreationLimit() {
		return this.currentAccount.subscription?.account_in_trail ? TRIAL_ACCOUNT_MAX_PORTALS : this.currentAccount.maxWorkspacesLimit;
	}
	get isCreatePortalDisabled() {
		return this.showNewCreatePortalFlow && this.portals?.length >= this.portalCreationLimit;
	}
	get canShowCreate() {
		return this.legacySingleAccMspEnabled || this.legacyMultiAccMspEnabled || this.itsmMultiplePortalsEnabled;
	}

	get isPortalDesigner() {
		return this.portals?.isAny?.('portalDesigner');
	}

	get canShowNoCodeBanner() {
		return !this.isListLoading && !this.isPortalDesigner && this.portals?.length > 0 && this.currentAccount.hasTempFeature('try_portal_designer_erm') && this.currentAccount.hasFeature('layout_customization');
	}

	get sidebarContent() {
		if(this.itsmMultiplePortalsEnabled) {
			return MULTIPORTAL_SIDE_BAR;
		}
		
		if(this.legacySingleAccMspEnabled) {
			return LEGACY_SA_MSP_SIDE_BAR;
		}
		else if(this.legacyMultiAccMspEnabled) {
			return LEGACY_MA_MSP_SIDE_BAR;
		}
		else {
			return LEGACY_SIDE_BAR;
		}
	}

	get emptyMessage() {
		return (this.meta?.unmapped_workspaces > 0)
		? this.intl.t('fs.portals.list.empty_search_clients_text', { count: this.meta?.unmapped_workspaces })
		: this.intl.t('fs.portals.list.empty_search_text', { search_term: this.searchTerm });
	}

	get canShowSearchBar() {
		return this.currentAccount.msp || this.legacyMultiAccMspEnabled || this.legacySingleAccMspEnabled || this.itsmMultiplePortalsEnabled;
	}

	get useClientSideSearch() {
		return this.itsmMultiplePortalsEnabled;
	}

	get displayedPortals() {
		if (this.useClientSideSearch) {
			return this.filteredPortals;
		}
		return this.portals;
	}

	get filteredPortals() {
		const portalsList = this.portals?.toArray?.() || [];
		if (!this.searchTerm?.trim()) {
			return portalsList;
		}
		const searchLower = this.searchTerm.toLowerCase().trim();
		return portalsList.filter(portal => {
			return portal?.name?.toLowerCase()?.includes(searchLower);
		});
	}

	get displayedCount() {
		if (this.useClientSideSearch) {
			return this.filteredPortals.length;
		}
		return this.count;
	}

	@task(function* () {
		const queryParams = {
			page: this.page,
			per_page: this.useClientSideSearch 
				? this.currentAccount.maxWorkspacesLimit 
				: this.perPage
		};
		if (!this.useClientSideSearch && this.searchTerm.length) {
			queryParams.query = this.searchTerm;
		}

		this.portals = yield this.store.query('portal', queryParams).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		});
	}).restartable() loadPortals;

	@action
	onPageChange(page) {
		this.page = page;
		this.loadPortals.perform();
	}

	@action
	onPerPageChange(perPage) {
		this.page = 1;
		this.portalsService.perPage = perPage;
		this.perPage = perPage;
		this.loadPortals.perform();
	}

	@action
	onSearch() {
		if (this.useClientSideSearch) {
			// Filtering happens automatically via getter
			return;
		}
		// Server-side search
		this.page = 1;
		this.loadPortals.perform();
	}

	@action
	onClearSearch() {
		this.searchTerm = '';
		if (this.useClientSideSearch) {
			// Client-side search - no server call needed
			return;
		}
		// Server-side search
		this.page = 1;
		this.loadPortals.perform();
	}

	@action
	openCreateSlider() {
		this.showCreateSlider = true;
	}

	@action
	closeCreateSlider() {
		this.showCreateSlider = false;
	}

	@action
	onCreatePortalSuccess() {
		this.showCreateSlider = false;
		this.page = 1;
		this.loadPortals.perform();
	}
}