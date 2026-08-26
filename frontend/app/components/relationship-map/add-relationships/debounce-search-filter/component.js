import Component from '@glimmer/component';
import { task, timeout } from 'ember-concurrency';
import { action } from '@ember/object';

// Constants
import {
	ADD_MODAL_PROPERTIES
} from 'freshservice/constants/relationship-map';

export default class AddRelationships extends Component {
	@(task(function* (term) {
		
		yield timeout(ADD_MODAL_PROPERTIES.SEARCH_DEBOUNCE_INTERVAL);

		yield this.args.searchNodes(term);

	}).restartable()) search;

	@action
	clearSearch(e) {
		e.preventDefault();
		e.stopPropagation();
		// Clear the search by calling the search action with empty string
		this.search.perform('');
		// Also clear the input field value
		const searchInput = document.querySelector('[data-test-id="relationship-node-search"]');
		if (searchInput) {
			searchInput.value = '';
		}
	}
}
