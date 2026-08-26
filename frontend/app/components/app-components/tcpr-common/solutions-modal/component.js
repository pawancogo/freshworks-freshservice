import Component from '@glimmer/component';
import { action } from '@ember/object';
import { openUrl } from 'freshservice/utils/common';
import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { task, timeout } from 'ember-concurrency';
import { loc } from '@ember/string';
import { reads } from 'macro-decorators';
import { isPresent } from '@ember/utils';
import { next } from '@ember/runloop';
import allyUtils from 'freshservice/utils/ally-utils';

const DEBOUNCE_MS = 350;
const NEW_SOLUTION_PAGE_URL = 'a/solutions/articles/new';

export default class AppComponentsTcprCommonSolutionsModalComponent extends Component {
	@service solutions;
	@service currentUser;
	@service currentAccount;
	@service fetch;
	@service announcer;
	@service flashMessages;
	@service workspaces;
	@service intl;
	@service store;

	@tracked searchText = "";
	@tracked selectedLanguage = [];
	@tracked solutionsList = [];
	@tracked showSolutionDetails = false;
	@tracked showNewSolutionModal = false;
	@tracked selectedSolution;
	@tracked selectedSolutionData;
	@tracked isRightPaneOpen = false;

	@reads('args.solutionBaseURL') solutionURL;

	get solutionURLWithQuerySeparator() {
		let url = this.solutionURL;
		let querySeperator = url.includes('?') ? '&' : '?';
		return `${this.solutionURL}${querySeperator}`;
	}

	get solutionURLWithSearchKey() {
		return `${this.solutionURLWithQuerySeparator}search_key=%@`;
	}

	get solutionWithLanguageURL() {
		return `${this.solutionURLWithQuerySeparator}language=%@`;
	}

	get solutionSearchWithLanguageURL() {
		return `${this.solutionURLWithQuerySeparator}language=%@&search_key=%@`;
	}

	get entityModel() {
		return this.args.entityModel;
	}

	get canShowNewLink() {
		return this.solutions.agentHasPermission && this.currentUser.hasAbility('publish_solution');
	}

	get hasSecondaryLanguages() {
		return this.solutions.supportedLanguages?.length;
	}

	get canShowLanguageFilter() {
		return this.args.enableLanguageFilter && this.solutions.hasMultiLingual && this.hasSecondaryLanguages;
	}

	get solutionSearchUrl() {
		return this.searchText ? this.urlWithSearchText : this.urlWithoutSearchText;
	}

	get urlWithSearchText() {
		let encodedSearchText = encodeURIComponent(this.searchText);
		return this.canShowLanguageFilter
			? loc(this.solutionSearchWithLanguageURL, [this.entityModel.displayId, this.selectedLanguage.code, encodedSearchText])
			: loc(this.solutionURLWithSearchKey, [this.entityModel.displayId, encodedSearchText]);
	}

	get urlWithoutSearchText() {
		return this.canShowLanguageFilter
			? loc(this.solutionWithLanguageURL, [this.entityModel.displayId, this.selectedLanguage.code])
			: loc(this.solutionURL, [this.entityModel.displayId]);
	}

	get isInsertURLFeatureSupported() {
		const valuePassedFromParentComponent = this.args.isInsertURLFeatureSupported;
		return isPresent(valuePassedFromParentComponent) ? valuePassedFromParentComponent : true;
	}

	get useQuickPreview() {
		return this.args.useQuickPreview;
	}

	get modalClassBindings(){
		return `insert-solution-modal ${this.useQuickPreview ? 'quick-preview-modal' : ''}`;
	}

	get rightPaneIcon(){
		return this.isRightPaneOpen ? 'collapse' : 'expand';
	}

	get rightPaneTooltipText(){
		return this.intl.t(`fs.common.${this.isRightPaneOpen ? "collapse" : "expand"}`);
	}

	get activeSolutionId(){
		return this.selectedSolution?.id;
	}

	constructor() {
		super(...arguments);
		this.validateLanguage();
		this.selectedLanguage = this.getSelectedLanguage(this.currentUser.language) ||
			this.getSelectedLanguage(this.solutions.currentLang) ||
			this.getSelectedLanguage('en') || [];

		this.fetchSuggestedSolution.perform(this.solutionSearchUrl);
	}

	@action
	getSelectedLanguage(languageToSelect) {
		return this.solutions.accountLanguages?.find(({ code }) => code === languageToSelect);
	}

	// For solution module, language validation is happening in route
	// This cant be used from here and laguage validation is needed for solution service
validateLanguage(language) {
	const defaultLang = this.currentAccount.language;
	const supportedLang = this.currentAccount.secondaryLanguages;
	const accountLanguages = [...supportedLang, defaultLang];
	let validateLang = (language) => (language && accountLanguages.includes(language)) ? language : null;
	const currentLang = validateLang(language) || defaultLang;
	this.solutions.defaultLang = defaultLang;
	this.solutions.currentLang = currentLang;
	this.solutions.supportedLang = supportedLang;
}

resetSelectionOnClose() {
	if(!this.isRightPaneOpen){
		this.selectedSolution = null;
	}
}

clearSelectionIfNotInList() {
	if(!this.useQuickPreview || !this.activeSolutionId) return;

	const isActiveSolutionInList = this.solutionsList?.some(solution => solution.id === this.activeSolutionId);

	if(!isActiveSolutionInList){
		this.selectedSolution = null;
	}
}

addExpandedClassToModal() {
	const modalContainer = document.querySelector('.insert-solution-modal.quick-preview-modal');
	if (modalContainer) {
		if (this.isRightPaneOpen) {
			modalContainer.classList.add('modal-expanded');
			this.announcer.a(this.intl.t('fs.solutions.quick_preview.opened'), { delay: 500 });
		} else {
			modalContainer.classList.remove('modal-expanded');
		}
	}
}

	@task(function* (searchTerm) {
		yield timeout(DEBOUNCE_MS);
		if(searchTerm?.trim().length !== 1) {
			this.fetchSuggestedSolution.perform(this.solutionSearchUrl);
		}
	}).restartable() onSolutionSearch;

	@task(function * (url) {
		if(this.currentAccount.isMultiWorkspaceMode) {
			let querySeperator = url.includes('?') ? '&' : '?';

			url = `${url}${querySeperator}workspace_id=${this.entityModel.workspaceId}`;
		}

		yield this.fetch.request(url)
			.then((response) => {
				this.solutionsList = response;
				this.solutionsList?.map((solution) => {
					solution.isMLSuggested = false;
				});
				this.clearSelectionIfNotInList();
				const translationPath = allyUtils.searchResultTranslationPath(response.length);
				this.announcer.a(this.intl.t(translationPath, { count: response.length }), { delay: 1000 });
			})
			.catch(() => {
					this.flashMessages.danger(this.intl.t("fs.errors.something_went_wrong"));
			});
	}).drop() fetchSuggestedSolution;

	@task(function * (solution) {
		return yield this.store.findRecord('article', solution.id, {
			adapterOptions: {
				entityId: this.entityModel.displayId,
				module: this.args.moduleName
			}
		}).then((response) => {
				return response;
			})
			.catch(() => {
				this.flashMessages.danger(this.intl.t("fs.errors.something_went_wrong"));
			});
	}).drop() fetchSolutionDetails;

	@task(function * (solution, isMLSuggested) {
		const response = yield this.fetchSolutionDetails.perform(solution, isMLSuggested);
		if(!response) return;

		const params = {
			parentType: "solution_article",
			dataHash: {
					data: response,
					isMLSuggested: isMLSuggested,
					type: "content"
			}
		}
		this.args.insertSolution(params);
	}).drop() fetchAndInsertSolution;

	@task(function * (solution) {
		if(solution?.is_external) return;
		this.selectedSolutionData = yield this.fetchSolutionDetails.perform(solution);
	}).drop() fetchSelectedSolution;

	@action
	openNewSolutionArticle() {
		if (this.args.enableSolutionCreate) {
			this.showNewSolutionModal = true;
		} else {
			openUrl(NEW_SOLUTION_PAGE_URL, 0, true);
		}
	}

	@action
	handleLanguageChange(language) {
		this.selectedLanguage = language;
		this.fetchSuggestedSolution.perform(this.solutionSearchUrl);
	}

	@action
	onSolutionClick(solution) {
		const isDifferentSolution = this.activeSolutionId !== solution.id;
		this.selectedSolution = solution;
		if(this.useQuickPreview) {
			isDifferentSolution && this.fetchSelectedSolution.perform(solution);
			return !this.isRightPaneOpen && this.toggleRightPane();
		}

		if (solution.is_external) {
			window.open(solution.url, "_blank", 'noopener,noreferrer');
		} else {
			this.showSolutionDetails = true;
		}
	}

	@action
	handleBack() {
		this.showSolutionDetails = false;
		this.showNewSolutionModal = false;
	}

	@action
	insertContent(solution, isMLSuggested) {
		if (this.args.skiSolutionFetchOnInsert) {
			this.args.insertSolution(solution);
		} else {
			this.fetchAndInsertSolution.perform(solution, isMLSuggested);
		}
	}

	@action
	insertURL(solution, isMLSuggested) {
		let params = {
			parentType: "solution_article",
			dataHash: {
					data: solution,
					isMLSuggested: isMLSuggested,
					type: "url"
			}
		};
		this.args.insertSolution(params);
	}

	@action
	clearSearch() {
		this.searchText = '';
		this.fetchSuggestedSolution.perform(this.solutionSearchUrl);
	}

	@action
	toggleRightPane(){

		this.isRightPaneOpen = !this.isRightPaneOpen;

		this.resetSelectionOnClose()

		// Wait for DOM to update, then manually add/remove the class
		next(() => {
			this.addExpandedClassToModal();
		});
	}
}
