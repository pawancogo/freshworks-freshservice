import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { assert } from '@ember/debug';
import { action, set } from '@ember/object';
import { inject as service } from '@ember/service';
import { debounce } from '@ember/runloop';
import { task, all } from 'ember-concurrency';
import { gt, reads } from 'macro-decorators';
import { SELECT_INCIDENT_URLS, SELECT_INCIDENT_DEFAULT_INCLUDE_PARAMS, SELECT_INCIDENT_FORM_FIELDS } from 'freshservice/constants/tickets/common';
import { jsonStringify } from 'freshservice/utils/common';

/**
 * @class SelectIncidentComponent
 * @extends Component
 *
 * This component will show the list of incident along with the passed with filters.
 * It allows user to search with the given passed searchQuery using a search box, and user can select any item in the results.
 * Once the user select any item in the results, the callback argument will be called with the selected incident record.
 *
 * @argument {object} object - [Mandatory argument] object is needed to pass to the radio list field.
 * @argument {string} property - [Mandatory argument] property is needed to pass to the radio list field.
 * @argument {object} filter - It will be passed as query_hash along with ticket list api if needed
 * @argument {string} searchQuery - It will be passed as query along with ticket search api if needed
 * @argument {function} onIncidentSelect - The callback function which will be called once user select any incident in the radio list.
 * @argument {string} searchPlaceholder - Will be showed as search placeholder if passed
 * @argument {string} searchSuggestion - Will be showed as search results heading text if passed
 * @argument {string} emptyMessage - will be showed as empty message if no incidents found if passed
 */

export default class SelectIncidentComponent extends Component {
	searchPlaceholder = this.args.searchPlaceholder || 'fs.common.search_text';
	searchSuggestion = this.args.searchSuggestion || 'fs.common.matching_suggestions';
	emptyMessage = this.args.emptyMessage || 'fs.common.no_results_found';
	emptySearchMessage = this.args.emptySearchMessage || 'fs.common.no_results_found';

	@tracked incidents;
	@tracked recentIncidents;
	@tracked searchTerm;
	@tracked ticketFields;

	@reads('args.metaFields', []) metaFields;

	@service fetch;
	@service intl;
	@service store;
	@service flashMessages;

	@gt('incidents.length', 0) hasIncidents;

	get isIncidentsLoading() {
		return this.loadIncidents.isRunning;
	}

	get isSearchRunning() {
		return this.searchIncidentsTask.isRunning;
	}

	get options() {
		return this.searchTerm?.length ? this.incidents : this.recentIncidents;
	}

	constructor() {
		super(...arguments);
		assert('The "object" argument is required', typeof this.args.object === 'object');
		assert('The "property" argument is required', typeof this.args.property === 'string');
		this.loadIncidents.perform();
	}

	get includeParams() {
		return [SELECT_INCIDENT_DEFAULT_INCLUDE_PARAMS, this.args.includeFields].filter(Boolean).join(',');
	}

	get shouldLoadTicketFields() {
		return this.metaFields?.some(field => SELECT_INCIDENT_FORM_FIELDS.includes(field));
	}

	@(task(function* () {
		let filterUrl = SELECT_INCIDENT_URLS.DEFAULT_INCIDENT_LIST + `&include=${this.includeParams}`;
		if(this.args.filter) {
			filterUrl += `&query_hash=${jsonStringify(this.args.filter)}`;
		}

		const requests = [
			this.fetch.request(filterUrl).catch(() => {
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			})
		];

		if (this.shouldLoadTicketFields) {
			requests.push(this.store.findAll('ticket-form-field'));
		}

		const [results, ticketFields] = yield all(requests);

		this.ticketFields = ticketFields;
		this.recentIncidents = results?.tickets || [];
	}).drop().cancelOn('deactivate')) loadIncidents;

	@(task(function* (searchText) {
		let searchURL = this.intl.formatMessage(SELECT_INCIDENT_URLS.SEARCH_INCIDENT_LIST, { search_term: searchText }) + `&include=${this.includeParams}`;
		if(this.args.searchQuery) {
			searchURL += `&query=${this.args.searchQuery}`;
		}

		const results = yield this.fetch.request(searchURL).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		});

		this.incidents = results?.length ? results : [];
	}).drop().cancelOn('deactivate')) searchIncidentsTask;

	@action
	debouncedOnIncidentSearch(value) {
		debounce(this, this.onIncidentSearch, value, 150);
	}

	@action
	onIncidentSearch(searchText = null) {
		const canSearch = this.searchTerm != searchText;
		this.searchTerm = searchText;
		if (searchText.length > 0 && canSearch) {
			this.searchIncidentsTask.perform(this.searchTerm);
		}
	}

	@action
	updateSelection(object, property, value) {
		if(this.args.onIncidentSelect) {
      this.args.onIncidentSelect(object, property, value);
    }
    else {
      set(object, property, value);
    }
	}
}
