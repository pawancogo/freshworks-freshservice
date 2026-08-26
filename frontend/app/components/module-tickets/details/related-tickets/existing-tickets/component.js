import Component from '@glimmer/component';
import { task, timeout } from 'ember-concurrency';
import { action, computed } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { inject as service } from "@ember/service";
import { isEmpty } from '@ember/utils';
import allyUtils from 'freshservice/utils/ally-utils';
const DEBOUNSE_MS = 350;
const SEARCH_TERM_MIN_LENGTH = 2;
const RESOLVED_STATUS = 5;

export default class ModuleTicketDetailsRelatedTicketsComponent extends Component {
	@service intl;
	@service store;
	@service announcer;
	@service moment;
	@service workspaces;

	@tracked loadingSearch = false;
	@tracked searchResults = [];
	@tracked searchText = "";
	@tracked noTicketsSelected = false;
	resolvedStatus = RESOLVED_STATUS;
	constructor() {
		super(...arguments);
		this.loadSuggestedTickets.perform();
	}
	
	@(task(function*(queryParams = {}) {
		let results;
		if (this.args.isParentTicketFlow) {
			results = yield this.args.ticketModel.suggestedParentTickets(queryParams);
		} else {
			results = yield this.args.ticketModel.suggestedTickets(queryParams);
		}
		const searchResultsFound = (isEmpty(results) ? 0 : results.search_results.length);

		const translationPath = allyUtils.searchResultTranslationPath(searchResultsFound);
		this.announcer.a(this.intl.t(translationPath, { count: searchResultsFound }), { delay: 1000 });
		
		if ( isEmpty(results)){
			this.searchResults= [];
			return;
		}
		results = results.search_results;
		this.searchResults = results;
	}).restartable()) loadSuggestedTickets;

	@(task(function*() {
		yield timeout(DEBOUNSE_MS);

		if (this.searchText.length < SEARCH_TERM_MIN_LENGTH) return;

		yield this.loadSuggestedTickets.perform({ search_term: this.searchText });
	}).restartable()) onInputChange;
	escapePress() {
		this.resetSearchTextFn();
	}
	@action
	clear() {
		this.escapePress();
	}
	@action
	triggerOnChange() {
		this.onInputChange.perform();
	}
	@action
	keyPressed(event) {
		if (event.keyCode === 27)
			this.escapePress();
	}
	@action
	resetSearchResults(){
		if(this.searchText == "")
			this.searchResults = [];
	}
	@action
	resetSearchTextFn(){
		this.searchText = "";
	}

	@action
	resetExistingSearch(e) {
		e.preventDefault();
		e.stopPropagation();
		this.searchText = "";
		this.searchResults = [];
		// Reload the original suggested tickets
		this.loadSuggestedTickets.perform();
	}

	@computed
	get closed(){
		return this.closed;
	}

	willDestroy() {
		super.willDestroy(...arguments);
		this.args.clearChildTickets();
	}
}