import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { task } from 'ember-concurrency';
import EmberObject, { action } from '@ember/object';
import translatePaths from 'freshservice/utils/translate-path-value';
import { htmlSafe } from '@ember/template';
import {
	VIEWS,
	UNASSIGNED_PATH,
	INSIGHTS_TABLE_COLUMNS,
	KNOWLEDGE_INSIGHTS_ENDPOINT,
} from 'freshservice/constants/knowledge-insights';

const INSIGHTS_PER_PAGE = 10;
export default class KnowledgeInsightsComponent extends Component {
	@service intl;
	@service fetch;
	@service flashMessages;
	@service currentUser;
	@service router;
	@service('freddy.addon') freddyAddons;

	@tracked refreshedOn;
	@tracked view = VIEWS.UNASSIGNED;
	@tracked customHeaders = {};
	@tracked cues = [];
	@tracked selectedCueId = null;
	@tracked selectedCueDetails = {};
	@tracked toggleCueDetailsModal = false;
	@tracked cueHelpfulModal = false;
	@tracked cueModel = null;
	@tracked isHelpful = null;
	@tracked feedbackMessage = '';
	@tracked page = 1;
	@tracked assignToAgentModalProperties = {};
	@tracked meta = {};
	moduleConfig = {
		module: 'solution',
		modulePlural: 'solutions',
	};
	@tracked perPage = INSIGHTS_PER_PAGE;

	views = VIEWS;

	get columns() {
		let columns = INSIGHTS_TABLE_COLUMNS.map((column) => {
			const updatedColumn = { ...column };
			if (this.customHeaders[updatedColumn.valuePath]) {
				updatedColumn.label = this.customHeaders[updatedColumn.valuePath];
			}
			return updatedColumn;
		});
		if (this.view === VIEWS.UNASSIGNED) {
			columns = columns
				.filter((column) => column.name !== 'Assigned_Ticket')
				.map((column) => {
					switch (column.name) {
						case 'Assign_to_Agent':
							return {
								...column,
								cellComponent:
									'module-knowledge-insights/cell-components/assign-to-agent',
							};
						case 'label':
							return { ...column, valuePath: 'summary_text'  };
						case 'summary':
							return { ...column, valuePath: 'summary' };
						default:
							return column;
					}
				});
		} else {
			columns = columns
				.filter((column) => column.name !== 'mentions_count')
				.map((column) => {
					if (['label', 'summary'].includes(column.name)) {
						return { ...column, valuePath: 'summary_text' };
					}
					return column;
				});
		}
		return columns;
	}

	constructor() {
		super(...arguments);
		translatePaths(INSIGHTS_TABLE_COLUMNS, this.intl);
		let {cueId, showCueDetails} = this.router.currentRoute?.queryParams;
		showCueDetails = Boolean(showCueDetails);
		if(showCueDetails) {
			this.view = VIEWS.ASSIGNED
			cueId = Number(cueId)
		}
		this.fetchInsights.perform().then(()=> {
			if(showCueDetails) {
				this.selectedCueId = cueId;
				this.toggleCueDetailsModal = true;
				this.fetchCueDetails.perform(cueId);
			}
		});
	}

	resetProp() {
		this.selectedCueDetails = {};
		this.cueModel = null;
		this.modalProperties = {
			open: false,
		};
	}

	@(task(function* () {
		const view_path =
			this.view === VIEWS.UNASSIGNED ? UNASSIGNED_PATH : this.view;
		const url = `${KNOWLEDGE_INSIGHTS_ENDPOINT}/${view_path}?page=${this.page}`;
		yield this.fetch
			.request(url)
			.then((response) => {
				if (this.view === VIEWS.UNASSIGNED) {
					this.refreshedOn = response.refresh_date;
				}
				this.customHeaders = response.custom_headers || {};
				this.cues =
					this.view === VIEWS.UNASSIGNED
						? response.suggested_cues
						: response.assigned_cues;
				this.meta = Object.assign({}, this.meta, response.meta_information);
			})
			.catch(() => {
				this.flashMessages.danger(
					this.intl.t('fs.errors.something_went_wrong')
				);
			})
	}).restartable())
	fetchInsights;

	@(task(function* (cueId) {
		this.resetProp();
		const isAssignedView = this.view === VIEWS.ASSIGNED;
		const url = `${KNOWLEDGE_INSIGHTS_ENDPOINT}/${cueId}?assigned=${isAssignedView}`;
		let selectedCue = this.cues.find((cue) => cue.id == cueId);
		yield this.fetch
			.request(url)
			.then((response) => {
				this.selectedCueDetails = response.knowledge_cue;
				if (isAssignedView) {
					this.selectedCueDetails.responder_name = selectedCue.responder_name;
					this.selectedCueDetails.ticket_display_id =
						selectedCue.ticket_display_id;
					this.selectedCueDetails.human_display_id =
						selectedCue.human_display_id;
				} else {
					this.selectedCueDetails.summary = selectedCue.summary;
				}
				this.cueModel = EmberObject.create({
					isAssigned: isAssignedView,
					knowledge_cue: response.knowledge_cue,
				});
			})
			.catch(() => {
				this.flashMessages.danger(
					this.intl.t('fs.errors.something_went_wrong')
				);
			})
	}).restartable())
	fetchCueDetails;

	get totalItems() {
		return this.meta.total_items || 0;
	}

	get isAssignedActive() {
		return this.view === this.views.ASSIGNED ? 'active' : '';
	}

	get isUnassignedActive() {
		return this.view === this.views.UNASSIGNED ? 'active' : '';
	}

	get hasCues() {
		return this.cues.length;
	}

	get description() {
		return this.view === VIEWS.UNASSIGNED ? this.selectedCueDetails.summary : this.selectedCueDetails.summary_text
	}

	get showEmptyState() {
		return !this.fetchInsights.isRunning && !this.cues.length;
	}

	get learnMoreLink() {
		return 'https://support.freshservice.com/support/solutions/articles/50000003780-knowledge-insights-';
	}

	get showAssignToAgent() {
		return this.cueModel && this.assignToAgentModalProperties.open;
	}

	get emptyMessage() {
		const { training_status } = this.meta;
		const { cues, learnMoreLink } = this;

		const translations = {
			success: !cues.length && htmlSafe(this.intl.t('fs.knowledge_insights.not_enough_data_description', { learnMoreLink })),
			in_progress: htmlSafe(this.intl.t('fs.knowledge_insights.analyzing_service_desk_description', { learnMoreLink })),
			fallback: htmlSafe(this.intl.t('fs.knowledge_insights.analyzing_service_desk_description', { learnMoreLink })),
		};

		return translations[training_status] || translations.fallback;
	}

	@action
	setAssignedView() {
		this.view = VIEWS.ASSIGNED;
		this.page = 1;
		this.fetchInsights.perform();
	}

	@action
	setPageNav(page) {
		this.page = page;
		this.fetchInsights.perform();
	}

	@action
	rowClickCallback(entity, event) {
		let colType = event.target.attributes['data-row-id'].value;
		this.selectedCueId = entity.id;
		this.fetchCueDetails.perform(entity.id);
		if (colType === 'cue-link') {
			this.toggleCueDetailsModal = true;
		} else if (colType === 'assign-to-agent') {
			this.openAssignAgent();
		}
		this.freddyAddons.logMetricsApi.perform({ path: '/kb_insights/cue_opened', payload: { cue_id: entity.id } });
	}

	@action
	cueHelpful() {
		const CUE_HELPFUL = `${KNOWLEDGE_INSIGHTS_ENDPOINT}/${this.selectedCueDetails.id}/feedback`;
		this.fetch
			.request(CUE_HELPFUL, {
				method: 'POST',
				body: {
					user_id: this.currentUser.userId,
					is_helpful: this.isHelpful,
					message: this.feedbackMessage,
				},
			})
			.then(() => {
				this.selectedCueDetails = { 
					...this.selectedCueDetails, 
					feedback: { 
					  ...this.selectedCueDetails.feedback, 
					  is_helpful: this.isHelpful 
					} 
				  };
				this.flashMessages.success(
					this.intl.t('fs.solutions.insights.cues.cue_helpful.submit')
				);
			})
			.catch(() => {
				this.flashMessages.danger(
					this.intl.t('fs.errors.something_went_wrong')
				);
			})
			.finally(() => {
				this.isHelpful = null;
				this.feedbackMessage = '';
				this.closeFeedbackCallback();
			});
	}

	@action
	updownVote(type) {
		this.cueHelpfulModal = true;
		this.isHelpful = type === 'up';
	}

	@action
	openAssignAgent() {
		this.assignToAgentModalProperties = {
			open: true,
			title: 'fs.solutions.insights.cues.resolve_cue.assign_agent',
			subTitle: 'fs.solutions.insights.cues.resolve_cue.assign_agent_desc',
			action: 'assign_agent',
		};
		this.toggleCueDetailsModal = false;
	}

	@action
	closeFeedbackCallback() {
		this.cueHelpfulModal = false;
	}

	@action
	closeDetailsCallback() {
		this.toggleCueDetailsModal = false;
	}

	@action
	toggleView(view, dropdown) {
		this.view = view;
		this.page = 1;
		dropdown.actions.close();
		this.fetchInsights.perform();
	}
}
