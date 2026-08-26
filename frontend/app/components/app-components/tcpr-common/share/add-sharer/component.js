import Component from '@glimmer/component';

import { isBlank } from '@ember/utils';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { task, timeout } from 'ember-concurrency';
import { inject as service } from '@ember/service';
import { MODULE_CONFIG as TICKETS_MODULE_CONFIG } from 'freshservice/constants/tickets/module-config';
import { appendAutoCompleteQueryParams } from 'freshservice/utils/workspace';

const SEARCH_OPTIONS = {
	MIN_SEARCH_LENGTH: 2,
	DEBOUNCE_MS: 350,
	API_URL_DEFAULT: '/search/autocomplete/requesters',
	API_URL_RESTRICTED: '/search/autocomplete/agents',
}

export default class AppComponentsTcprCommonShareAddSharerComponent extends Component {
	@service intl;
	@service fetch;
	@service store;
	@service currentUser;
	@service flashMessages;
	@service currentAccount;

	@tracked selectedUsersToShare = [];

	get sharersIds() {
		return this.args.sharers ? this.args.sharers.map((sharer) => +sharer.id) : [];
	}

	get isDisabledSharerButton() {
		return !this.selectedUsersToShare.length || this.isSharing;
	}

	get isSharing() {
		return this.addSharer.isRunning;
	}

	get parentModel() {
		return this.args.parentModel;
	}

	/**
	 * Method to filter out the already sharers, current users and the currently selected users from the search result
	 * @param {*} options
	 * @returns filtered results
	 */
	filteredSelectedValue(options) {
		// sharers + current user + current-selected values
		let userIds = [...this.sharersIds, this.currentUser.userId, ...this.selectedUsersToShare.map((user) => user.id)];
		return options.filter((option) => !userIds.includes(option.id));
	}

	/**
	 * Method to compose the search url based on ticket_sharing_restricted_group_or_workspace setting enable/disable
	 * ticket_sharing_restricted_group_or_workspace -> true -> search url will be default url to fetch all users
	 * ticket_sharing_restricted_group_or_workspace -> false -> search url will agent filter url, with restricted workspace and group
	 * @param {string} searchTerm
	 * @returns {string} - return the composed url
	 */
	composeSearchUrl(searchTerm) {
		let queryHash = { q: searchTerm }
		let isRestricted =  false;
		let url = SEARCH_OPTIONS.API_URL_DEFAULT;
		// Allow agents to share tickets in restricted group / workspaces with users outside the group / workspace.
		if(!this.args.isShareRestrictedEntityOutsideEnabled) {
			// if restricted workspace, include workspace_id in query params
			if (this.parentModel.workspaceId && this.parentModel.workspace?.restricted) {
				isRestricted = true;
				queryHash['workspace_id'] = this.parentModel.workspaceId;
			}
			// if restricted group, include group_id in query params
			let group = this.parentModel.groupId && this.store.peekRecord('group', this.parentModel.groupId)
			if (this.currentAccount.hasFeature('secret_groups') && group && group.restricted) {
				isRestricted = true;
				queryHash['group_id'] = this.parentModel.groupId;
				if (this.parentModel.workspaceId) {
					queryHash['workspace_id'] = this.parentModel.workspaceId;
				}
			}
		}

		if(isRestricted) {
			queryHash['include_basic_info'] = true;
			url = SEARCH_OPTIONS.API_URL_RESTRICTED;
		}
		// includeAgents is applicable only for MSP mode
		return appendAutoCompleteQueryParams({
			basePath: url + '?' + new URLSearchParams(queryHash).toString(),
			workspaceId: this.parentModel.workspaceId,
			currentAccount: this.currentAccount,
			baseCondition: this.args.module === TICKETS_MODULE_CONFIG.module,
			includeAgents: true
		});
	}

	@(task(function* (term) {
		try {
			if (isBlank(term) || term.length < SEARCH_OPTIONS.MIN_SEARCH_LENGTH) {
				return [];
			}
			yield timeout(SEARCH_OPTIONS.DEBOUNCE_MS);
			let response = yield this.fetch.request(this.composeSearchUrl(term), { method: 'GET' }, true);
			let { results } = yield response.json();
			return this.filteredSelectedValue(results);
		} catch {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
  }).restartable()) searchUsers;

	@task(function* () {
		if(this.selectedUsersToShare.length) {
			try {
				yield this.args.addSharer(this.selectedUsersToShare);
				// once saved reset the selected values for multiselect
				this.selectedUsersToShare = [];
			} catch(e) {
				let errorMessage = this.intl.t('fs.errors.something_went_wrong');
				if(e?.errors?.length) {
					if(e.errors[0].detail?.code === 'max_sharer_emails_added') {
						errorMessage = this.intl.t('fs.common.shared_entity.share_action.max_sharer_emails_added');
					}
				}
				this.flashMessages.danger(errorMessage);
			}
		}
	}).restartable() addSharer;

	@action
	onFieldChange(users) {
		this.selectedUsersToShare =users;
	}
}
