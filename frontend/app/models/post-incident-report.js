import Model, { attr, belongsTo } from '@ember-data/model';
import { validator, buildValidations } from 'ember-cp-validations';
import { inject as service } from '@ember/service';
import { A } from '@ember/array';
import { memberAction } from 'ember-api-actions';
import {
	PIR_STATE_DETAILS,
	PIR_APPROVAL_STATE_OPTIONS,
	PIR_STATE,
} from 'freshservice/constants/post-incident-report';
import { MI_PREFIX_ID } from 'freshservice/constants/post-incident-reports/list';
import { APPROVAL_ID_BY_KEY } from 'freshservice/constants/common/approvals';

const Validations = buildValidations({
	subject: [
		validator('presence', {
			presence: true,
			ignoreBlank: true
		}),
    validator('length', { min: 1, max: 255 })
	]
});

export default class PostIncidentReportModel extends Model.extend(Validations) {
	@service intl;
	@service currentAccount;
	@service('approval') approvalService;

	@attr('string') subject;

	@attr('string') contentHtml;

	@attr('number') ticketId;

	// PIR States - ( 1 - Draft, 2 - In-Review, 3 - Published, 4 - Deleted )
	@attr('number', { defaultValue: 1 }) state;

	// PIR Approval States - ( 0 - Requested, 1 - Approved, 2 - Rejected, 3 - Cancelled, 4 - Not Requested )
	@attr('number', { defaultValue: 4 }) approvalStatus;

	@attr('raw', { defaultValue: () => A([]) }) impactedServices;

	@attr('date', { readOnly: true }) createdAt;

	@attr('date', { readOnly: true }) updatedAt;

	@attr('number') workspaceId;

	@attr('boolean') isRelatedIncidentEnabled;

	@attr('number') postIncidentReportTemplateId;

	@belongsTo('ticket') ticket;

	@belongsTo('agent') updatedBy;

	@belongsTo('agent', { async: false }) user;

	@belongsTo('workspace') workspace;

	@belongsTo('post-incident-report-template') postIncidentReportTemplate;

	get getStateDetails() {
		return PIR_STATE_DETAILS;
	}

	get stateLabel() {
		const stateDetails = this.getStateDetails[this.state];
		return stateDetails ? this.intl.t(stateDetails.labelKey) : '';
	}

	get approvalStatusLabel() {
		const approvalStatusDetails =
			PIR_APPROVAL_STATE_OPTIONS[this.approvalStatus];
		return approvalStatusDetails
			? this.intl.t(approvalStatusDetails.labelKey)
			: '';
	}

	get humanDisplayId() {
		return `#PIR-${this.id}`;
	}

	// '89766' --> '#MI-89766'
	get formattedIncidentId() {
		const incidentId = this.ticketId;
		return incidentId ? `${MI_PREFIX_ID}${incidentId}` : '';
	}

	get stateDetails() {
		return this.getStateDetails[this.state];
	}

	get approvalStatusDetails() {
		return PIR_APPROVAL_STATE_OPTIONS[this.approvalStatus];
	}

	get overallStateDetails() {
		const isDraftWithApproval =
			this.state === PIR_STATE.draft &&
			this.approvalStatus !== APPROVAL_ID_BY_KEY['not_requested'];
		// Special case: published PIR with requested approvalStatus(this.state === PIR_STATE.published && this.approvalStatus === APPROVAL_ID_BY_KEY['requested']),  where the user update group for the published PIR.
		const isPublishedWithRequestedApproval =
			this.state === PIR_STATE.published &&
			this.approvalStatus === APPROVAL_ID_BY_KEY['requested'];

		const useApprovalStatus = isDraftWithApproval || isPublishedWithRequestedApproval;

		return useApprovalStatus ? this.approvalStatusDetails : this.stateDetails;
	}

	fetchApprovalChains = memberAction({
		path: 'approval-chains',
		type: 'GET',
		adapterOptions(model) {
			return {
				ticketId: model.ticketId,
			};
		},
		after(response) {
			if (response?.approval_chains) {
				this.approvalService.pushApprovalsToStore(response.approval_chains);

				/**
				 * Since the state update might take some time (due to communication between ITIL Desk and the microservice API),
				 * we update the PIR approval status only when the PIR state is published and the chain status is requested.
				 * This occurs when a user updates the group for a published PIR.
				 * This workaround will be removed once the issue is fixed on the backend.
				 */
				const chainStatus = response.approval_chains[0]?.approval_status;
				if (
					this.state === PIR_STATE.published &&
					chainStatus === APPROVAL_ID_BY_KEY['requested']
				) {
					this.approvalStatus = chainStatus;
				}
			}
			return response;
		},
	});
}