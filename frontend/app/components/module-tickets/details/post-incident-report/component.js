import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import { set, action } from '@ember/object';
import { reads } from 'macro-decorators';
import { pluralize } from 'ember-inflector';
import { POST_INCIDENT_REPORT, WIDGET_ID_BY_NAME } from 'freshservice/constants/widgets-sidebar/tickets/details';
import {
	getSelfRequestApprovals,
	shouldShowApprovalAction,
} from 'freshservice/utils/post-incident-reports';
import { APPROVAL_ID_BY_KEY } from 'freshservice/constants/common/approvals';
import { PIR_STATE, PIR_APPROVAL_API_URLS } from 'freshservice/constants/post-incident-report';

export default class AppComponentsPostIncidentReportComponent extends Component {
	@service store;
	@service currentUser;
	@service currentAccount;
	@service('approval') approvalService;
	@service fetch;
	@service('sockets.post-incident-report-rts') postIncidentReportRts;
	@service intl;
	@reads('args.ticketModel') ticketModel;
	@reads('postIncidentReportRts.updates') rtsUpdates;

	@tracked reportData = null;

	constructor() {
		super(...arguments);
		if (this.ticketModel?.postIncidentReportId) {
			this.fetchReport.perform();
		}
			let systemUser = this.store.peekRecord('agent', this.currentAccount.systemUser?.id);
			if (this.currentAccount.systemUser?.id && !systemUser) {
				this.store.pushPayload({
					'agent': this.currentAccount.systemUser
				});
			}
	}

	get postIncidentReportWidgetId() {
		return WIDGET_ID_BY_NAME[POST_INCIDENT_REPORT];
	}

	get pirRoute() {
		return +this.reportData?.belongsTo('updatedBy')?.value()?.get('id') === this.currentAccount?.systemUser?.id
			? 'tickets.show.post-incident-report.edit'
			: 'tickets.show.post-incident-report.show';
	}

	get selfApprovalDetails() {
		return getSelfRequestApprovals(
			this.store,
			this.reportData,
			this.currentUser
		);
	}

	get showApprovalAction() {
		return (
			this.reportData?.approvalStatus === APPROVAL_ID_BY_KEY['requested'] &&
			shouldShowApprovalAction(
				this.selfApprovalDetails,
				this.currentUser.isAssumedUser,
				this.args.restrictBusinessAgentAccess
			)
		);
	}

	get modelType() {
		return pluralize(this.reportData?.constructor.modelName);
	}

	get apiOverrides() {
		return {
			urls: PIR_APPROVAL_API_URLS,
			params: {
				displayId: this.reportData?.id,
				sourceModuleName: pluralize(this.ticketModel.constructor.modelName),
				sourceId: this.ticketModel.displayId,
			},
		};
	}

	get overallStateDetails() {
		return this.reportData?.overallStateDetails;
	}

	/**
	 * Show the reload button once RTS changes found
	 */
	get showRefreshNotification() {
		const { updatesCount = 0, visible = false } = this.rtsUpdates || {};
		return visible && updatesCount > 0;
	}

	/**
	 * Notification details to show the reload icon
	 */
	get notificationLabel() {
		const { updatesCount = 0 } = this.rtsUpdates || {};

		return this.intl.t('fs.tickets.post_incident_report.refresh_message', {
			count: updatesCount,
		});
	}

	/**
	 * Hide refresh notification after clicked close button
	 */
	@action
	hideNotification() {
		this.postIncidentReportRts.setUpdates({ visible: false });
	}

	/**
	 * Refresh the post incident report once clicked refresh
	 */
	@action
	async onRefreshClicked() {
		// First refresh the ticket model to get latest postIncidentReportId
		await this.ticketModel.reload();

		if (this.ticketModel?.postIncidentReportId) {
			this.fetchReport.perform();
		} else {
			set(this, 'reportData', null);
			this.postIncidentReportRts.resetUpdates();
		}
	}

	@(task(function* () {
		let pirReference = this.ticketModel.belongsTo('postIncidentReport');
		let postIncidentReportModel = yield pirReference.reload({
			adapterOptions: {
				ticketId: this.ticketModel.id,
			},
		});
		set(this, 'reportData', postIncidentReportModel);
		this.postIncidentReportRts.resetUpdates();
		/**
		 * Since the state update might take some time (due to communication between ITIL Desk and the microservice API),
		 * we update the PIR approval status only when the PIR state is published and the chain status is requested.
		 * This occurs when a user updates the group for a published PIR.
		 * This workaround will be removed once the issue is fixed on the backend.
		 * this.reportData?.state === PIR_STATE.published this needs to be removed once the issue is fixed on the backend.
		 */
		if (this.reportData?.approvalStatus === APPROVAL_ID_BY_KEY['requested'] || this.reportData?.state === PIR_STATE.published) {
			yield this.reportData.fetchApprovalChains();
		}
	}).drop())
	fetchReport;
}