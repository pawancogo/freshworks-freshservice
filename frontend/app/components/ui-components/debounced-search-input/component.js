import Component from '@ember/component';
import { task, timeout } from 'ember-concurrency';
import { set } from '@ember/object';
import { reads } from '@ember/object/computed';
import { isPresent } from '@ember/utils';

const DEBOUNCE_DELAY = 350;   // ms

export default Component.extend({
	tagName: '',
	searchTerm: '',
	previousSearch: '',
	isActive: false,
	resetSearch: false,
	showClear: reads('searchTerm'),

	searchTask: task(function* (searchText = '') {
		set(this, 'searchTerm', searchText);

		yield timeout(DEBOUNCE_DELAY);

		// This will be true if we are passing onSearch callback instead of searchAction
		if (this.onSearch) {
			this.send('triggerSearchWithValidation');
		} else {
			this.send('triggerSearch');
		}
	}).restartable(),


	init() {
		this._super(...arguments);
		let minLength = isPresent(this.searchTermMinLength) ? this.searchTermMinLength : 1;
		set(this, 'minLength', minLength);
		set(this, 'previousSearch', this.searchTerm);
	},

	_invokeIfDefined(_action, ...args) {
		if(typeof _action === "function") {
			_action.apply(this, args);
		}
	},

	actions: {
		triggerSearch() {
			let searchText = this.searchTerm || '';
			let minLengthCheck = searchText.length >= this.minLength;

			if (minLengthCheck) {
				let searchAction = this.searchAction;
				searchAction && searchAction(searchText);
			} else {
				this._invokeIfDefined(this.onInvalidLength, searchText);
			}
		},

		triggerSearchWithValidation(refreshResults = false, reset = false) {
			if(this.resetSearch) {
				// Reset search will be set to true, if input is programatically cleared 
				this.previousSearch = null;
				set(this, 'resetSearch', false);
			}
			// remove any trailing spaces in the search
			const searchTerm = this.searchTerm?.trimLeft() || '',
			searchEvent = {
				searchTerm: this.searchTerm,
				refreshResults: refreshResults,
				reset: reset
			};

			set(this, 'searchTerm', searchTerm);
			// Cond1: If search length is invalid and no previous search was made
			// Cond2: If search length is empty and previousSearch was made
			// Cond3: If search length is valid and previousSearch is diff from current search (handle, search triggered on enter)

			if (searchTerm.length < this.minLength && !this.previousSearch) {
				return;
			} else if (!searchTerm.length && this.previousSearch) {
				this.previousSearch = null;
				searchEvent.refreshResults = true;
			} else if (searchTerm.length >= this.minLength && this.previousSearch != searchTerm.trim()) {
				this.previousSearch = searchTerm;
				searchEvent.refreshResults = true;
			}
			
			this._invokeIfDefined(this.onSearch, searchEvent);
		},

		onFocusIn() {
			set(this, 'isActive', true);
			this._invokeIfDefined(this.onFocusIn)
		},

		onFocusOut() {
			set(this, 'isActive', false);
			this._invokeIfDefined(this.onFocusOut);
		},

		onEscapePress() {
			set(this, 'isActive', false);
			this._invokeIfDefined(this.onEscapePress);
		},

		clear(){
			set(this, 'searchTerm', '');
			this._invokeIfDefined(this.onClear);
			if (this.onSearch) {
				this.send('triggerSearchWithValidation', true, true);
			}
		}
	}
});
