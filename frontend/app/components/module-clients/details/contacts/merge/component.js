import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { task, timeout } from 'ember-concurrency';
import { isBlank } from '@ember/utils';
// eslint-disable-next-line ember/no-computed-properties-in-native-classes
import EmberObject, { action, computed } from '@ember/object';
import { loc } from '@ember/string';
import { appendAutoCompleteQueryParams } from 'freshservice/utils/workspace';
import { SEARCH_CONSTANTS } from 'freshservice/constants/clients/common';
import { MAX_CONTACTS_TO_MERGE, ERROR_CODES } from 'freshservice/constants/clients/contacts';

export default class ContactMergeComponent extends Component {
	@service store;
	@service intl;
	@service fetch;
	@service currentAccount;
	@service flashMessages;
	@tracked contact;
	@tracked showConfirmationModal = false;
	@tracked searchModel = EmberObject.create({ childContacts: [] });
	@tracked resetKey = 1;
	@tracked searchTerm = '';
	schemaLoaded = true;
	fieldOptions = {
		allowExternalAction: true,
	};

	@action
	onModelClose() {
		this.showConfirmationModal = false;
		this.args.onModelClose();
	}

	@action
	confirmMergeAction() {
		this.showConfirmationModal = true;
	}

	@action
	async mergeContacts() {
		const selectedContacts = this.searchModel.childContacts
			.map((contact) => contact.id)
			.join(',');
		const url = `requesters/${this.model.id}/merge?secondary_requesters=${selectedContacts}`;
		try {
			await this.fetch.request(url, {
				method: 'PUT',
			});
			this.flashMessages.success(
				this.intl.t('fs.clients.contact.merge_contact_success')
			);
			this.onModelClose();
		} catch (err) {
			let errorMessage = this.intl.t('fs.clients.contact.merge_contact_failure')
			if (err?.code === ERROR_CODES.MERGE_EMAIL_LIMIT_EXCEEDED || (err?.errors && err.errors.find((error) => error.code === ERROR_CODES.MERGE_EMAIL_LIMIT_EXCEEDED || error.detail?.code === ERROR_CODES.MERGE_EMAIL_LIMIT_EXCEEDED))) {
				errorMessage = this.intl.t('fs.clients.contact.merge_contact_failure_with_limit', {
					count: MAX_CONTACTS_TO_MERGE
				});
			}
			this.flashMessages.danger(errorMessage);
		}
	}

	@action
	buildSelection() {
		return null;
	}

	@action
	onFieldChange(value) {
		const isContactAlreadySelected = this.searchModel.childContacts.some(
			(contact) => contact.id === value.id
		);
		if (!isContactAlreadySelected) {
			this.searchModel.set('childContacts', [
				...this.searchModel.childContacts,
				value,
			]);
		}
	}

	@action
	onRemoveChildContact(contactId) {
		const filteredChildContacts = this.searchModel.childContacts.filter(
			(contact) => contact.id !== contactId
		);
		this.searchModel.set('childContacts', filteredChildContacts);
	}

	// eslint-disable-next-line ember/require-computed-property-dependencies
	@computed('searchModel.childContacts.[]')
	get isNextActionDisabled() {
		return this.searchModel.childContacts.length === 0;
	}

	get model() {
		return this.args.model;
	}

	get selectedContactIds() {
		return this.searchModel.childContacts.map((contact) =>
			contact.id.toString()
		);
	}

	get canShowClearBtn() {
		return this.searchTerm.length;
	} 

	@(task(function* (term) {
		if (isBlank(term) || term.length < SEARCH_CONSTANTS.MIN_SEARCH_LENGTH) {
			return [];
		}

		yield timeout(SEARCH_CONSTANTS.SEARCH_DEBOUNCE_MS);

		let searchURL = appendAutoCompleteQueryParams({
			basePath: loc(SEARCH_CONSTANTS.SEARCH_REQUESTER_URL, term),
			workspaceId: this.args.clientId,
			currentAccount: this.currentAccount,
		});
		let response = yield this.fetch.request(
			searchURL,
			SEARCH_CONSTANTS.SEARCH_REQUEST_OPTIONS
		);
		const omittedContactIds = [this.model.id, ...this.selectedContactIds];

		const result = response.results.filter(
			(result) => !omittedContactIds.includes(result.id.toString())
		);

		return result;
	}).restartable())
	searchContacts;

	@action
	async triggerSearch(term) {
		this.searchTerm = term;
		return await this.searchContacts.perform(term);
	}

	@action
	clearSearch() {
		this.searchTerm = '';
		this.resetKey++;
	}

	@action
	onClose() {
		this.clearSearch();
	}
}
