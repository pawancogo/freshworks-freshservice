import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';

import { inject as service } from '@ember/service';
import { set, action, setProperties } from '@ember/object';
import { task } from 'ember-concurrency';
import { run } from '@ember/runloop';

import {
	POST_INCIDENT_REPORT_FORM_FIELDS,
	FEEDBACK_FIELDS,
	FEEDBACK_MAIL_TYPE
} from 'freshservice/constants/froala-editor/post-incident-report';
import { MODULE_CONFIG } from 'freshservice/constants/tickets/module-config';
import { FREDDY_STATES } from 'freshservice/constants/post-incident-report';
import { getTicketFormFieldsPlaceholders } from 'freshservice/utils/ticket-details-util';
import translatePaths from 'freshservice/utils/translate-path-value';
import { getStickyTopOffset } from 'freshservice/utils/common';

const DEFAULT_TEMPLATE = 'Freshservice PIR template';
export default class PostIncidentReportForm extends Component {
	@service intl;
	@service flashMessages;
	@service router;
	@service('module-fields') moduleFieldsService;
	@service currentAccount;
	@service currentUser;
	@service store;
	@service('sockets.pir-form-rts') pirFormRts;
	@service('freddy/addon') freddyAddons;
	@service('metrics.pir') pirMetrics;

	formSchema = null;
	postIncidentReportFields;
	transitionToRouteOnSave = 'tickets.show.post-incident-report';
	transitionToRouteOnCancel = this.postIncidentReportModel.isNew ? 'tickets.show.index' : this.transitionToRouteOnSave

	@tracked showCancelDialog = false;
	@tracked showDiscardFreddyPIRConfirmation = false;
	@tracked showFeedbackModal = false;
	@tracked transitionRoute = null;
	@tracked skipDiscardPopup = false;
	@tracked freddyState = this.args.pirStatus?.post_incident_report?.report_state;
	@tracked updatedById = null;
	@tracked selectedTemplate = null;

	feedbackFormFields = FEEDBACK_FIELDS;

	get stickyTop() {
		return getStickyTopOffset(64);
	}

	get postIncidentReportModel() {
		return this.args.postIncidentReportModel;
	}

	get ticketModel() {
		return this.args.ticketModel;
	}

	get isInprogress() {
		return this.freddyState === FREDDY_STATES.IN_PROGRESS;
	}

	get successMessageKey() {
		return this.postIncidentReportModel.isNew
			? 'fs.tickets.post_incident_report.new_pir_created_successfully'
			: 'fs.tickets.post_incident_report.update_post_incident_report';
	}

	get isFreddyRolePresent() {
		return this.currentUser.hasScopedAbilities(['freddy_post_incident_report'], this.args.ticketModel);
	}

	get isFreddyUser() {
			if (this.postIncidentReportModel?.isDestroyed || this.postIncidentReportModel?.isDestroying) {
				return false;
			}
			return +this.updatedById === this.currentAccount.systemUser?.id;
		}

	get isFreddyGeneratedPIR() {
    return this.isFreddyUser && !this.postIncidentReportModel.isNew;
	}

	get canShowFreddyBanner() {
		return (
			(this.selectedTemplate?.title === DEFAULT_TEMPLATE ||
				!this.postIncidentReportModel.isNew) &&
			this.isFreddyRolePresent &&
			this.currentAccount.hasFreddyConfig(
				'freddy_post_incident_report_enabled'
			) &&
			(this.postIncidentReportModel.isNew || this.isFreddyUser)
		);
	}

	get disableSaveButton() {
		return !this.postIncidentReportModel.hasDirtyAttributes && !this.isFreddyGeneratedPIR; 
	}

	get placeholderFieldOptions() {
		return this.postIncidentReportFields[1].fieldOptions;
	}

	get canShowRelatedIncident() {
		return this.postIncidentReportModel.isNew
			? this.selectedTemplate?.isRelatedIncidentEnabled
			: this.postIncidentReportModel.isRelatedIncidentEnabled;
	}

	get canShowCustomTemplateBanner() {
		return this.postIncidentReportModel.isNew;
	}

	get pirTemplatesList() {
		const pirTemplates = this.store.peekAll('post-incident-report-template');
		return pirTemplates.filter(template => (template.state === 1 && template.workspaceId === this.ticketModel.workspaceId));
	}

	get isFormDirty() {
		let _initialValues = {
			subject: this._initialSubject,
			contentHtml: this._initialContentHtml
		};
		const propertiesToCheck = Object.keys(_initialValues);
		const { isNew, hasDirtyAttributes } = this.postIncidentReportModel;
		const hasUserModified = propertiesToCheck.some(
			(prop) => this.postIncidentReportModel[prop] !== _initialValues[prop]
		);
		return isNew ? hasUserModified : hasDirtyAttributes;
	}

    get breadcrumbs() {
		return  [
			{
				title: this.intl.t("fs.modules.Tickets"),
				testId: 'module-tickets-title',
				linkToPjax: {
					transitionTo: {
						name: "tickets.view.index",
					}
				}
			},
			{
				title: '#' + this.ticketModel.humanDisplayId,
				testId: '#' + this.ticketModel.humanDisplayId,
				linkToPjax: {
					transitionTo: {
						name: "tickets.show.index"
					}
				}
			},
			{
				title: this.postIncidentReportModel.isNew ? this.intl.t("fs.tickets.post_incident_report.new_post_incident_report") : this.postIncidentReportModel.humanDisplayId
			}
		];
	}

	get isModernUI() {
		return window.mode === 'modern-ui';
	}

	get scrollSelector() {
		return this.isModernUI ? '.post-incident-report-container' : null;
	}

	@(task(function* (id) {
		this.selectedTemplate = this.store.peekRecord('post-incident-report-template', id);
		if(!this.selectedTemplate.contentHtml) {
			yield this.store.findRecord('post-incident-report-template', id, {
				reload: true,
				adapterOptions: {
					workspaceId: this.ticketModel.workspaceId
				}
			});
		}
		setProperties(this.postIncidentReportModel, {
			contentHtml: this.selectedTemplate.contentHtml,
			postIncidentReportTemplateId: this.selectedTemplate.id,
			isRelatedIncidentEnabled: this.selectedTemplate.isRelatedIncidentEnabled
		});
	}).drop()) setTemplateData

	@(task(function* () {
		if(this.canShowCustomTemplateBanner) {
			const primaryTemplate = this.pirTemplatesList.find(template => template.primary === 1) || this.pirTemplatesList.firstObject;
			if (primaryTemplate) {
				yield this.setTemplateData.perform(primaryTemplate.id);
				this._initialContentHtml = this.selectedTemplate.contentHtml;
			}
		}
	}).drop()) handleCustomTemplate

	constructor() {
		super(...arguments);
		this.handleCustomTemplate.perform();
		this.postIncidentReportFields = POST_INCIDENT_REPORT_FORM_FIELDS.map(field => {
			return { ...field }
		});
		const { subject, contentHtml } = this.postIncidentReportModel;
		this._initialSubject = subject;
    this._initialContentHtml = contentHtml;
		translatePaths(this.postIncidentReportFields, this.intl);
		this.setDynamicPlaceholders(this.postIncidentReportFields);
		this.formSchema = {
			name: 'post-incident-report-form',
			formOptions: { class: 'ember-form' },
			fields: this.postIncidentReportFields,
		};
		this.router.on('routeWillChange', this, this.handleTransition);
		let systemUser = this.store.peekRecord('agent', this.currentAccount.systemUser?.id);
		if (this.currentAccount.systemUser?.id && !systemUser) {
			this.store.pushPayload({
				'agent': this.currentAccount.systemUser
			});
		}
		this.setUpdatedBy();
		if(this.isInprogress) {
			this.initRTS();
		}
		else {
			this.initRTS(true);
		}
	}


	/**
	 * Fetches and sets the ID of the user who last updated the post incident report.
	 * It first checks if the relationship exists, then either retrieves the cached value
	 * or loads it asynchronously.
	 */

	async setUpdatedBy() {
		const updatedByRelationship =
			this.postIncidentReportModel?.belongsTo('updatedBy');
		if (updatedByRelationship) {
			const updatedBy =
				updatedByRelationship.value() || (await updatedByRelationship.load());
			this.updatedById = updatedBy?.get('id');
		}
	}

	/**
	 * -> show the cancel dialog if transition changed to new route
	 * @param {*} transition -> current transition route
	 */

	handleTransition(transition) {
		if (this.transitionRoute || this.skipDiscardPopup) {
			return true;
		} else if (
			transition.from?.name != transition.to?.name &&
			this.isFormDirty
		) {
			this.showCancelDialog = true;
			this.transitionRoute = transition.to.name;
			transition.abort();
		}
	}

	/**
	 * -> set dynamic placeholders in post incident report form fields for description
	 * @param {*} postIncidentReportFormFields -> PIR form fields constant
	 */

	setDynamicPlaceholders(postIncidentReportFormFields) {
		const contentHtmlField = postIncidentReportFormFields.find(
			(field) => field.name === 'contentHtml'
		);
		set(contentHtmlField, 'fieldOptions', {
			...contentHtmlField.fieldOptions,
			dynamicPlaceholders: { ticket_fields: this.getTicketFields.bind(this) },
		});
	}

	/**
	 * -> async function to fetch the ticket form fields
	 */

	async getTicketFields() {
		await this.getTicketFormFields.perform();
		return getTicketFormFieldsPlaceholders(this.ticketFormFields, this.intl);
	}
  
	/**
	 * Transitions the router to the new Post-Incident-Report (PIR) route.
	 */
	transitionToNewPIR() {
		this.router.transitionTo(
			'tickets.show.post-incident-report.new',
			this.ticketModel.displayId
		);
	}

	@(task(function* () {
		yield this.moduleFieldsService.fetchModuleFields.perform(
			MODULE_CONFIG.module,
			null,
			this.ticketModel.workspaceId
		);
		this.ticketFormFields = this.moduleFieldsService.ticketFormFields;
	}).restartable())
	getTicketFormFields;

	@(task(function* () {
		yield this.postIncidentReportModel
			.save({
				adapterOptions: {
					ticketId: this.ticketModel.displayId,
					isFreddyPirReportGenerated:
						!this.postIncidentReportModel.hasDirtyAttributes &&
						this.isFreddyGeneratedPIR,
				},
			})
			.then(() => {
				this.flashMessages.success(this.intl.t(this.successMessageKey));
				if (this.isFreddyGeneratedPIR) {
					this.pirMetrics.trackPirSuggestedResponseAccepted(this.ticketModel.displayId);
				}
				this.transitionRoute = this.transitionToRouteOnSave;
				this.ticketModel.reload().then(() => {
					this.router.transitionTo(
						this.transitionRoute,
						this.ticketModel.displayId
					);
				});
			})
			.catch(() => {
				this.flashMessages.danger(
					this.intl.t('fs.errors.something_went_wrong')
				);
			});
	}).restartable())
	savePostIncidentReport;


	@action
	onFreddyResponse(response) {
		if(response?.errors) {
			this.updateState(FREDDY_STATES.NOT_INITIATED);
		}
		else {
			this.ticketModel.reload().then(() => {
				this.skipDiscardPopup = true;
				this.router.transitionTo('tickets.show.post-incident-report.edit', this.ticketModel.displayId);
			});
		}
	}

	@action
	initRTS(isNotAutoSubscribe) {
		const rtsOptions = { reuseInstanceIfExisting: true, callback: this.onFreddyResponse };
		if(isNotAutoSubscribe) {
			rtsOptions['autoSubscribeAfterInit'] = false;
		}
		// second param (reuseExistingInstance) is true, since RTS init triggered from route itself
		this.pirFormRts.initializeRTSConnection(this.ticketModel.displayId, rtsOptions);

		this.router.on('routeWillChange', this.pirFormRts.removePIRCallback);
		window.addEventListener('beforeunload', this.beforeUnloadListener);
	}

	@action onSave() {
		let { validations, hasDirtyAttributes } = this.postIncidentReportModel;
		if (validations.isValid && (hasDirtyAttributes || this.isFreddyGeneratedPIR)) {
			this.savePostIncidentReport.perform();
		} else {
			run.later(() => window.scrollTo({ top: 0, behavior: 'smooth' }), 10);
		}
	}

	@action
	updateState(value) {
		set(this, 'freddyState', value);
	}

	@action onCancel() {
		this.showCancelDialog = true;
	}

	@action cancelEditorChanges() {
		this.postIncidentReportModel.rollbackAttributes();
		this.showCancelDialog = false;
		if (!this.transitionRoute) {
			this.transitionRoute = this.transitionToRouteOnCancel;
		}
		this.router.transitionTo(this.transitionRoute);
	}

	@action
	cancelTransition() {
		this.transitionRoute = null;
	}

	@action
	onDiscardFreddyPIR() {
		this.showDiscardFreddyPIRConfirmation = true;
	}

	@action
	cancelContentDialog() {
		this.showDiscardFreddyPIRConfirmation = false;
	}

	@action async discardFreddyPIR() {
		try {
			await this.postIncidentReportModel.destroyRecord({
				adapterOptions: { ticketId: this.ticketModel.displayId },
			});
			this.ticketModel.reload();
			this.showFeedbackModal = true;
		} catch (error) {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		} finally {
			this.showDiscardFreddyPIRConfirmation = false;
		}
	}

  @action
  toggleFeedbackModal() {
    this.showFeedbackModal = !this.showFeedbackModal;
  }

	@action
	onSuccessFeedback() {
		this.transitionToNewPIR();
		this.flashMessages.success(
			this.intl.t(
				'fs.tickets.post_incident_report.freddy.feedback.success_message'
			)
		);
	}

	@action
	onCancelFeedback() {
		this.transitionToNewPIR();
	}

	@action
	getFeedbackFormPayload(feedbackData) {
		const feedbackSubject = `[Major Incident Management][AccountID: ${this.currentAccount.id}][TicketID: ${this.ticketModel.displayId}]: `;
		let feedbackMsg = '';
		if (feedbackData?.feedbackOptionsList?.length || feedbackData?.feedbackComments) {
			feedbackMsg = feedbackData.feedbackOptionsList?.join('\n') || '';
			if (feedbackData.feedbackComments) {
				feedbackMsg += `\n\n${feedbackData.feedbackComments}`;
			}
		}

		return {
			feedbackMailType: FEEDBACK_MAIL_TYPE,
			feedbackSubject,
			feedbackMsg,
		};
	}

	willDestroy() {
		super.willDestroy(...arguments);
		this.destroyRTS();
		if (this.currentAccount.systemUser?.id) {
			this.store.peekRecord('agent', this.currentAccount.systemUser?.id)?.unloadRecord();
		}
		this.router.off('routeWillChange', this, this.handleTransition);
	}

	@action
	beforeUnloadListener() {
		this.destroyRTS();
	}

	@action
	destroyRTS(shouldCloseSocket = true) {
		if(this.canShowFreddyBanner) {
			try {
				this.pirFormRts.closeRTSConnection(shouldCloseSocket);
				this.router.off('routeWillChange', this.pirFormRts.removePIRCallback);
				window.removeEventListener('beforeunload', this.beforeUnloadListener);
			} catch(error) {
				console.error("Destroy RTS ERROR:", error.message);
			}
		}
	}
}
