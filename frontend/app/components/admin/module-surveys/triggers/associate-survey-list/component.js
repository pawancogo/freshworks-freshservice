import Component from '@glimmer/component';
import InfinityModel from 'ember-infinity/lib/infinity-model';

import { action } from '@ember/object';
import { isPresent } from '@ember/utils';
import { tracked } from '@glimmer/tracking';
import { task, timeout } from 'ember-concurrency';
import { inject as service } from '@ember/service';
import { DEBOUNCE_TIMEOUT, SEARCH_TERM_MIN_LENGTH } from 'freshservice/constants/triggers/form'

const extendedInfinityModel = InfinityModel.extend({
	canLoadMore: true,

	buildParams() {
		let params = this._super(...arguments);
		delete params.page;
		delete params.per_page;

		const meta = new URLSearchParams(this.meta?.next?.href);
		params['next_token'] = meta?.get('next_token');
		return params;
	},

	afterInfinityModel(data) {
		this.canLoadMore = isPresent(data?.meta?.next);
	}
});

const extendedSearchInfinityModel = InfinityModel.extend({
	canLoadMore: true,

	buildParams() {
		let params = this._super(...arguments);
		delete params.per_page;

		return params;
	},

	afterInfinityModel(data) {
		this.canLoadMore = isPresent(data?.meta?.next);
	}
});

export default class AssociateSurveyListComponent extends Component {
	@service intl;
	@service store;
	@service fetch;
	@service infinity;
	@service workspaces;
	@service flashMessages;
	@service currentAccount;
	@service ('survey-serv') surveyServService;

	@tracked searchTerm = null;
	@tracked searchEnabled = false;
	@tracked selectedSurveyId = null;
	@tracked selectedSurveyData = null;
	@tracked previewModeOff = true;

	constructor() {
		super(...arguments);
		this.fetchSurveyItemsTask.perform();
	}

	get model() {
		return this.args.model;
	}

	get updatedSurveyList() {
		return this.searchEnabled ? this.fetchedSurveyItemsOnSearch : this.fetchedSurveyItems;
	}

	get fetchedSurveyItems() {
		return this.fetchSurveyItemsTask?.lastSuccessful?.value;
	}

	get fetchedSurveyItemsOnSearch() {
		return this.fetchSurveyOnSearchTask?.lastSuccessful?.value;
	}

	get disableAddSurveyBtn() {
		return !isPresent(this.selectedSurveyId);
	}

	@action
	onSurveySelect(survey) {
		if(this.selectedSurveyId != survey.id) {
			this.selectedSurveyId = survey.id;
			this.fetchSurveyDataTask.perform(this.selectedSurveyId, survey.workspaceId);
		}
	}

	@(task(function* (surveyId, wsId) {
		try {
			let result = yield this.fetch.request(`ws/${wsId}/satisfaction-surveys/${surveyId}`)
			this.selectedSurveyData = result.survey;
		} catch {
			this.flashMessages.clearMessages();
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}).drop()) fetchSurveyDataTask;

	@action
	onAddSurveyBtnClick() {
		this.model.surveyId = this.selectedSurveyId;
		this.model.survey = this.store.peekRecord('survey', this.selectedSurveyId);

		this.args.toggleAssociateSurveyModal?.();
	}

	@action
	loadMore(config) {
		config.canLoadMore && this.infinity.infinityLoad(config);
	}

	@(task(function* () {
		let params = { next_token: null };

		try {
			let results = yield this.infinity.model('survey', params, extendedInfinityModel);
			return results;
		} catch {
			this.flashMessages.clearMessages();
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}).drop()) fetchSurveyItemsTask;

	@(task(function* () {
		yield timeout(DEBOUNCE_TIMEOUT);

		const term = this.searchText;

		if (term.length < SEARCH_TERM_MIN_LENGTH) {
			this.searchEnabled = false;
			this.searchTerm = null;
			return;
		}

		this.searchEnabled = true;
		this.searchTerm = term;

		let params = { q: this.searchTerm, adapterOptions: { surveySearch: true } };

		try {
			let results = yield this.infinity.model('survey', params, extendedSearchInfinityModel);
			return results;
		} catch {
			this.flashMessages.clearMessages();
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}).restartable()) fetchSurveyOnSearchTask;

	@action
	togglePreviewModeOn(survey) {
		this.previewModeOff = false;
		this.selectedSurveyId = survey.id;
		this.fetchSurveyDataTask.perform(this.selectedSurveyId, survey.workspaceId);

		this.surveyServService.toggleNewTriggerModalClassName(true, 'preview-mode');
	}

	willDestroy() {
		super.willDestroy(...arguments);
		this.searchTerm = null;
		this.searchEnabled = false;
	}

}
