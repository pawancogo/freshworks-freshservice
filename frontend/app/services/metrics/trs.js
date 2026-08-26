import Service, { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';

export const TRS_SOURCES = {
	OUTER_BUTTON: 'reply_using_ai',
	INNER_BUTTON: 'after_reply_click',
	GHOST_TEXT: 'tab',
};

export default class TicketReplySuggesterMetricsService extends Service {
	@service currentAccount;
	@service currentUser;
	@service('freddy.addon') freddyAddons;

	ticketId; // Ticket id, where the reply suggested conversation is currently opened in
	hasSuggestedArticles; // Whether any solution articles are related to this ticket (via Freddy), and are suggest resolution steps text content
	hasSuggestedGroups; // Whether any groups are linked to this ticket (via Freddy)
	pageLoadTime; // The timestamp (ISO) when the page was loaded, to measure the time taken when send was done
	replyOpenedUsingAi; // Whether the editor was opened using the button action under "Reply using AI" from conversation bar, instead of just "Reply"
	replyOpenedUsingAiTime; // The timestamp (ISO) when the editor was opened using the button action under "Reply using AI" from conversation bar
	conversationId; // Unique ID create in FE, to keep track of whether actions were made on the same reply editor

	get trsMetricsPayload() {
		return {
			module_name: 'Ticket',
			module_id: this.ticketId,
			feature_name: 'response_suggester',
			event_type: 'click',
		};
	}

	setTicketDetails({
		ticketId = null,
		hasSuggestedArticles = null,
		hasSuggestedGroups = null,
		pageLoadTime = null,
	}) {
		this.ticketId = ticketId;
		this.hasSuggestedArticles = hasSuggestedArticles || false;
		this.hasSuggestedGroups = hasSuggestedGroups || false;
		this.pageLoadTime = pageLoadTime;
	}

	logTrsEnabledOnPageLoad() {
		this.logTRSAction('copilot_user_with_trs_access');
	}

	logDropdownOpened({ source = TRS_SOURCES.OUTER_BUTTON }) {
		this.logTRSAction('reply_using_ai_button_click', {
			suggested_articles: this.hasSuggestedArticles,
			suggested_groups: this.hasSuggestedGroups,
			source,
		});
	}

	logSuggestResolutionSelect({ source = TRS_SOURCES.OUTER_BUTTON }) {
		this.logTRSAction('trs_dropdown_clicked', {source, intent: 'suggest_resolution_steps'});
	}

	logOtherOptionSelect({ source = TRS_SOURCES.OUTER_BUTTON, otherOptionId }) {
		this.logTRSAction('trs_dropdown_clicked', {source, intent: otherOptionId});
	}

	logSendAction() {
		this.logTRSAction('ticket_reply_sent', {
			reply_open: this.replyOpenedUsingAiTime,
			reply_opened_using_ai: this.replyOpenedUsingAi || false,
			sent_at: new Date(),
			resolved_in: new Date() - this.replyOpenedUsingAiTime
		});
	}

	logTRSAction(metricType, payload) {
		this.logMetricsApi.perform({
			payload: {
				...this.trsMetricsPayload,
				module_id: this.ticketId,
				metric_type: metricType,
				reply_id: this.conversationId,
				...payload
			},
		});
	}

	@task(function* ({ payload }) {
		yield this.freddyAddons.logMetricsApi.perform({ path: '/response_suggester/click', payload });
	}).enqueue() logMetricsApi;
}
