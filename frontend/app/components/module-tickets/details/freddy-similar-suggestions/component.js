import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { task } from 'ember-concurrency';
import { inject as service } from '@ember/service';
import { isPresent } from '@ember/utils';
import { action } from '@ember/object';
import { reads } from 'macro-decorators';
import { FREDDY_SIMILAR_SUGGESTIONS_CONFIG } from 'freshservice/constants/tickets/details';
import translatePaths from 'freshservice/utils/translate-path-value';

const FREDDY_MODULES = ['ticket', 'change'];
const SCROLL_TO_SECTION = 'freddy-rca';

/**
 * @description
 * - This component is used to show the freddy suggested tickets or changes
 * - based on the given configuration as a banner.
 */
export default class ModuleTicketsDetailsFreddySimilarSuggestionsComponent extends Component {
	allowedModules = [];
	freddySimilarSuggestionsConfig;

	@tracked freddySimilarSuggestions = [];
	@tracked resolvedTicketsCount;
	@tracked resolvedChangesCount;
	
	@reads('args.ticketModel') ticketModel;

	@service intl;
	@service flashMessages;
	@service currentAccount;
	@service currentUser;
	@service router;
	@service similarSuggestions;
	@service('freddy.addon') freddyAddons;
	@service('freddy/freddy-feedback') freddyFeedback;

	get canShowBanner() {
		return this.freddySimilarSuggestions.length && this.freddyFeedback.similarTicketsCountOnDownvote !== 0;
	}

	get hasAnyResolvedCount() {
		return this.resolvedTicketsCount > 0 || this.resolvedChangesCount > 0;
	}

	get currentRoute() {
		return this.router.currentRoute?.name;
	}

	get similarTicketsCount() {
		return this.freddyFeedback.similarTicketsCountOnDownvote !== null
			? this.freddyFeedback.similarTicketsCountOnDownvote : null;
	}

	get isCopilotSidebarEnabled() {
		return this.currentUser.isCopilotSidebarEnabled(this.ticketModel);
	}

	constructor() {
		super(...arguments);
		this.freddySimilarSuggestionsConfig = translatePaths(FREDDY_SIMILAR_SUGGESTIONS_CONFIG, this.intl);
		this.fetchSimilarSuggestions.perform();
	}

	/**
	 * @description
	 * - This task is used to fetch the freddy suggested TCPR ids based on the privilege.
	 */
	@(task(function* () {
		this.allowedModules = FREDDY_MODULES.filter(module => {
			return this.freddySimilarSuggestionsConfig[module].canShow.call(this)
		})
		const response = yield this.similarSuggestions.getSimilarSuggestions.perform(this.allowedModules, this.freddySimilarSuggestionsConfig, this.ticketModel);
		if(isPresent(response)) {
			this.handleResponse(response);
		}
	}).drop()) fetchSimilarSuggestions;

	handleResponse(response) {
		this.allowedModules.forEach(module => {
			const suggestionData = response[module];
			if(suggestionData) {
				const freddyConfig = {...this.freddySimilarSuggestionsConfig[module]};
				freddyConfig.name = module;
				const filteredIds = freddyConfig.getIds(suggestionData).filter(id => !this.ticketModel.assocChangeCausesIds.includes(id));
				freddyConfig.count = filteredIds.length;
				if(freddyConfig.count > 0) {
					this.freddySimilarSuggestions.push(freddyConfig);
				}
			}
		});

		if (this.isCopilotSidebarEnabled) {
			this.resolvedTicketsCount = response?.ticket?.resolved?.length ?? 0;
			this.resolvedChangesCount = response?.change?.closed?.length ?? 0;
		}
	}

	// Returns the query params which is needed for traversing when the respective module navigation is clicked. 
	@action
	getQueryParams(module) {
		return { current_tab: this.freddySimilarSuggestionsConfig[module].queryParams, scroll_to_section: SCROLL_TO_SECTION };
	}

	@action
	handleSuggestionBannerClick() {
		const events = ['banner_clicked', 'suggestion_shown'];
	
		events.forEach(eventType => {
			const payload = this.freddyAddons.getTicketMetricsPayload(
				this.ticketModel.id,
				'similar_incident_suggester',
				eventType
			);
			this.freddyAddons.logMetricsApi.perform({
				path: '/similar_incident_suggester/click',
				payload
			});
		});
	}
	
}
