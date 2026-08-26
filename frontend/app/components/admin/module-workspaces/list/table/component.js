import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { task, timeout } from 'ember-concurrency';
import { action } from '@ember/object';
import { getTableConfig } from 'freshservice/constants/workspace/common';

const DEBOUNCE_MS = 350;

const MAX_WORKSPACE_LIMIT = 50;
export default class AdminModuleWorkspacesListTableComponent extends Component {
	@service intl;
	@service store;
	@service currentAccount;

	@tracked searchText = "";
	@tracked filteredData = this.args.model;

    columns = getTableConfig(this.intl);
	config = {
		createdWorkspaces: this.args.model,
	};

	get canIncreaseLimit() {
		let hasMultipleWorkspaces = this.store.peekAll('workspace').filter(ws => {
			return ws.templateType !== 'global'; // Multiple does not count global WS
		}).length > 1;
		const APPLICABLE_PLANS = ['Pro', 'Enterprise', 'BusinessTeamPro']; // TODO : Include Forest plan here with PM confirmation
		return APPLICABLE_PLANS.includes(this.currentAccount.subscription.subscription_plan)
			&& this.currentAccount.maxWorkspacesLimit < MAX_WORKSPACE_LIMIT
			&& hasMultipleWorkspaces;
	}

	@(task(function* (term = '') {
		term = term.trim().toLowerCase();
		yield timeout(DEBOUNCE_MS);
		this.filteredData = this.args.model.filter(item => item.name.toLowerCase().includes(term));
	}).restartable()) onWorkspaceSearch;

	@action
	clearWorkspaceSearch(e) {
		e.preventDefault();
		e.stopPropagation();
		this.searchText = "";
		// Also clear the input field value
		const searchInput = document.querySelector('[data-test-id="asset-search-bar"]');
		if (searchInput) {
			searchInput.value = '';
		}
		// Trigger search with empty term to reset filtered data
		this.onWorkspaceSearch.perform('');
	}
}
