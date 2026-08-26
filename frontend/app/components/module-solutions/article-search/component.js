import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { task, timeout } from 'ember-concurrency';
import { notEmpty } from '@ember/object/computed';

const SEARCH_URL = 'search/solutions.json';
const DEBOUNSE_MS = 350;

export default class ArticleSearch extends Component {
	@service solutions;
	@service fetch;
	@service intl;

	@tracked searchResults = [];
	@notEmpty('solutions.supportedLanguages') hasSecondaryLanguages;

	get placeholderText() {
		let category = this.args.model.category;
		if (category) {
			return category.name;
		} else {
			return this.args.model.folder.categoryName;
		}
	}

	@(task(function*() {
		yield timeout(DEBOUNSE_MS);
		const term = this.args.searchText;
		let queryParams = `?term=${term}`;

		this.searchResults = [];

		if (term.length < 2) {
			return
		}

		const categoryId = this.solutions.selectedCategoryId;
		if (categoryId) {
			queryParams = `${queryParams}&category_id=${categoryId}`;
		}

		if(this.solutions.hasMultiLingual && this.hasSecondaryLanguages) {
			queryParams = `${queryParams}&language=${this.solutions.currentLang}`;
		}

		const response = yield this.fetch.request(`${SEARCH_URL}${queryParams}`, {});
		let results = response.results;
		if (results.length === 0) {
			results = [{
				'id': '#',
				'title': this.intl.t("fs.solutions.article.zero_search_results", { 'searchText': term })
			}];
		}
		this.searchResults = results;

	}).restartable()) onInputChange;

	// added in latest ember.
	escapePress() {
		this.args.resetSearchTextFn();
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
		if(this.args.searchText == "")
			this.searchResults = [];
	}
}
