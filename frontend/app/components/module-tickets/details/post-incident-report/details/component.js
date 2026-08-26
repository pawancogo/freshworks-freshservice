import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { isPresent } from '@ember/utils';
import { reads } from 'macro-decorators';
import { inject as service } from '@ember/service';
import { set, action } from '@ember/object';
import TimeUtil from 'freshservice/utils/time-util';
import { task, all } from 'ember-concurrency';
import { htmlSafe } from '@ember/template';
import { pluralize } from 'ember-inflector';
import {
	EXPORT_DOC_FORMATS,
	PIR_STATE,
	PIR_APPROVAL_API_URLS,
} from 'freshservice/constants/post-incident-report';
import { pirConfigRequest } from 'freshservice/utils/post-incident-reports-config';
import {
	getSelfRequestApprovals,
	shouldShowApprovalAction,
	updateApprovalChainStatusMessage,
	getApprovalsCount,
} from 'freshservice/utils/post-incident-reports';
import { APPROVAL_ID_BY_KEY } from 'freshservice/constants/common/approvals';

export default class PostIncidentReportDetails extends Component {
	@reads('args.ticketModel') ticketModel;
	@reads('args.postIncidentReportModel') model;

	ticketModuleName = this.ticketModel.constructor.modelName;
	moduleName = this.model.constructor.modelName;

	@service intl;
	@service currentUser;
	@service currentAccount;
	@service agentsGroups;
	@service moment;
	@service dateTimeFormats;
	@service flashMessages;
	@service fetch;
	@service store;
	@service router;
	@service('approval') approvalService;
	@service('sockets.post-incident-report-rts') postIncidentReportRts;
	@service('sockets.post-incident-report-details-rts')
	postIncidentReportDetailsRts;

	@tracked agentInfo;
	@tracked isDeleteConfirmShown = false;
	@tracked showSubjectFormModal = false;
	@tracked pirConfig = null;
	@tracked showCreateGroupModal = false;
	@tracked showApprovalHistoryModal = false;
	@tracked isOpenSlider = false;
	@tracked approvalGroupToEdit;
	@tracked approvalChains;
	@tracked approvalsCount = 0;
	@tracked isEditConfirmShown = false;
	@tracked isUpdateApprovalConfirmShown = false;
	@tracked isPublishConfirmShown = false;

	exportDocFormats = EXPORT_DOC_FORMATS;
	pirState = PIR_STATE;
	approvalChainId;
	restrictBusinessAgentAccess =
		this.currentUser.isBusinessAgent &&
		!this.model.workspace?.businessWorkspace;

	constructor() {
		super(...arguments);
		this.loadInitialData.perform();
		this.approvalService.setUpdateHandler(this.updateApprovalChain);
		this.initializeRTSConnection();
	}

	get canPerformAction() {
		const workspaceId = this.ticketModel.workspaceId;
		return this.currentUser.hasAbility(
			'create_post_incident_report',
			workspaceId
		);
	}

	get updatedTime() {
		return TimeUtil.getAbsoluteDateTextWithoutSecs(
			this.model.updatedAt,
			this.moment,
			this.dateTimeFormats
		);
	}

	get canShowRelatedIncident() {
		return this.model.isRelatedIncidentEnabled;
	}

	get breadcrumbs() {
		return [
			{
				title: this.intl.t('fs.modules.Tickets'),
				testId: 'module-tickets-title',
				linkToPjax: {
					transitionTo: {
						name: 'tickets.view.index',
					},
				},
			},
			{
				title: '#' + this.ticketModel.humanDisplayId,
				testId: '#' + this.ticketModel.humanDisplayId,
				linkToPjax: {
					transitionTo: {
						name: 'tickets.show.index',
					},
				},
			},
			{
				title: this.model.isNew
					? this.intl.t(
							'fs.tickets.post_incident_report.new_post_incident_report'
					  )
					: this.model.humanDisplayId,
				testId: 'pir-display-id',
			},
		];
	}
	get modelType() {
		return pluralize(this.moduleName);
	}

	get ticketModelType() {
		return pluralize(this.ticketModuleName);
	}

	get apiOverrides() {
		return {
			urls: PIR_APPROVAL_API_URLS,
			params: {
				itemId: this.model.id,
				item_id: this.model.id,
				displayId: this.model.id,
				sourceModuleName: this.ticketModelType,
				sourceId: this.ticketModel.displayId,
			},
			responseConfig: {
				userListPath: 'reviewers',
			},
		};
	}

	get isApprovalsMandatory() {
		return this.pirConfig?.config?.approvals?.mandatory;
	}

	get showSendForApprovalButton() {
		const { state, approvalStatus } = this.model;
		const disallowedStates = [
			APPROVAL_ID_BY_KEY.requested,
			APPROVAL_ID_BY_KEY.approved,
		];

		return (
			state === this.pirState.draft &&
			!disallowedStates.includes(approvalStatus)
		);
	}

	get showWithdrawRequestButton() {
		let { approvalStatus } = this.model || {};
		return approvalStatus === APPROVAL_ID_BY_KEY['requested'];
	}

	get showPublishButton() {
		const { state, approvalStatus } = this.model || {};
		const isDraft = state === this.pirState.draft;

		return (
			isDraft &&
			(approvalStatus === APPROVAL_ID_BY_KEY['approved'] ||
				!this.isApprovalsMandatory)
		);
	}

	get overallStateDetails() {
		return this.model?.overallStateDetails;
	}

	get confirmationModalConfig() {
		if (this.isPublishConfirmShown) {
			return {
				shown: true,
				title:
					'fs.tickets.post_incident_report.publish.publish_post_incident_report',
				description:
					'fs.tickets.post_incident_report.publish.publish_description',
				action: this.onPublishClick,
			};
		}

		if (this.isEditConfirmShown) {
			return {
				shown: true,
				title: 'fs.tickets.post_incident_report.edit.edit_post_incident_report',
				description: this.showShareButton
					? 'fs.tickets.post_incident_report.edit.share_description'
					: 'fs.tickets.post_incident_report.edit.edit_description',
				action: this.onEditClick,
			};
		}

		if (this.isUpdateApprovalConfirmShown) {
			return {
				shown: true,
				title:
					'fs.tickets.post_incident_report.update_approval.request_for_approval',
				description:
					'fs.tickets.post_incident_report.update_approval.request_for_approval_description',
				action: this.onApprovalUpdate,
			};
		}

		return { shown: false };
	}

	/**
	 * Show the reload button once RTS changes found
	 */
	get showRefreshNotification() {
		const { updatesCount = 0, visible = false } =
			this.postIncidentReportRts.updates || {};
		return visible && updatesCount > 0;
	}

	/**
	 * Notification details to show the reload icon
	 */
	get notificationLabel() {
		const { updatesCount = 0 } = this.postIncidentReportRts.updates || {};

		return this.intl.t('fs.tickets.post_incident_report.refresh_message', {
			count: updatesCount,
		});
	}

	/**
	 * This is used to initialize the RTS connection for the post incident report details page
	 */
	initializeRTSConnection() {
		this.postIncidentReportDetailsRts.initializeRTSConnection(
			this.ticketModel.displayId,
			this.ticketModuleName
		);

		this.router.on('routeWillChange', this.beforeUnloadListener);
		window.addEventListener('beforeunload', this.beforeUnloadListener);
	}

	shouldShowEditConfirm() {
		let { approvalStatus, state } = this.model;

		return (
			[
				APPROVAL_ID_BY_KEY.approved,
				APPROVAL_ID_BY_KEY.requested,
				APPROVAL_ID_BY_KEY.rejected,
			].includes(approvalStatus) ||
			state === this.pirState.published
		);
	}

	shouldShowPublishConfirm() {
		let { approvalStatus } = this.model;

		return APPROVAL_ID_BY_KEY.requested === approvalStatus;
	}

	isPirPublished() {
		let { state } = this.model;
		return state === this.pirState.published;
	}

	shouldShowUpdateApprovalConfirm() {
		return this.isPirPublished();
	}

	@action
	beforeUnloadListener() {
		this.destroyRTS();
	}

	@action
	destroyRTS() {
		this.postIncidentReportDetailsRts.closeRTSConnection();
		this.router.off('routeWillChange', this.beforeUnloadListener);
		window.removeEventListener('beforeunload', this.beforeUnloadListener);
	}

	/**
	 * Hide refresh notification after clicked close button
	 */
	@action
	hideNotification() {
		this.postIncidentReportRts.updates = {
			...this.postIncidentReportRts.updates,
			visible: false,
		};
	}

	/**
	 * Refresh the post incident report once clicked refresh
	 */
	@action
	async onRefreshClicked() {
		// First refresh the ticket model to get latest postIncidentReportId
		await this.ticketModel.reload();
		this.postIncidentReportRts.resetUpdates();
		if (this.ticketModel?.postIncidentReportId) {
			await Promise.all([
				this.model.reload(),
				this.loadApprovalGroupList.perform(),
			]);
		} else {
			this.onClose();
		}
	}

	@action
	toggleCreateGroupModal(show) {
		this.approvalGroupToEdit = null;
		this.showCreateGroupModal = show;
	}

	@action
	toggleApprovalHistoryModal(show) {
		this.showApprovalHistoryModal = show;
		this.loadApprovalGroupList.perform();
	}

	@action
	setShareSliderOpen(show) {
		this.isOpenSlider = show;
	}

	@action
	onClose() {
		this.router.transitionTo('tickets.show.index');
	}

	@action
	async onStateChange(newState, dropdownElement = null) {
		if (dropdownElement?.actions?.close) dropdownElement.actions.close();
		set(this.model, 'state', newState);
		try {
			await this.model.save({
				adapterOptions: { ticketId: this.ticketModel.id },
			});
		} catch (error) {
			this.model.rollbackAttributes();
		}
	}

	@(task(function* () {
		yield all([
			this.fetchAgents.perform(),
			this.loadPirSettings.perform(),
			this.loadApprovalGroupList.perform(),
		]);
		this.postIncidentReportRts.resetUpdates();
	}).restartable())
	loadInitialData;

	/**
	 * Loads the PIR configuration.
	 */
	@(task(function* () {
		try {
			this.pirConfig = yield pirConfigRequest(
				this.fetch,
				this.ticketModel.workspaceId
			);
		} catch (error) {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}).drop())
	loadPirSettings;

	@(task(function* () {
		if (this.agentsGroups.isRunning) {
			yield this.agentsGroups.taskInstance;
			let systemUser = this.store.peekRecord(
				'agent',
				this.currentAccount.systemUser?.id
			);
			if (this.currentAccount.systemUser?.id && !systemUser) {
				this.store.pushPayload({
					agent: this.currentAccount.systemUser,
				});
			}
		}
		this.agentInfo = this.model.updatedBy;
	}).drop())
	fetchAgents;

	@(task(function* () {
		let response = yield this.model.fetchApprovalChains();
		if (response?.approval_chains?.length) {
			this.approvalChains = this.formatApprovalChains(response.approval_chains);
			this.approvalChainId = this.approvalChains[0].id;
			this.approvalsCount = this.getApprovalsCount();
		}
	}).drop())
	loadApprovalGroupList;

	@action
	async exportPIR(fieldType, dropdownElement) {
		dropdownElement.actions.close();
		try {
			await this.fetch.request(
				`tickets/${this.ticketModel.id}/post-incident-reports/${this.model.id}/export?type=${fieldType}`,
				{ method: 'POST' }
			);
			this.flashMessages.success(
				htmlSafe(
					this.intl.t(
						'fs.tickets.post_incident_report.export_success_message',
						{ email: this.currentUser.userEmail }
					)
				)
			);
		} catch {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}

	@action showDeleteConfirm() {
		this.isDeleteConfirmShown = true;
	}

	@action onApprovalUpdate() {
		if (
			this.shouldShowUpdateApprovalConfirm() &&
			!this.isUpdateApprovalConfirmShown
		) {
			this.isUpdateApprovalConfirmShown = true;
		} else {
			this.isUpdateApprovalConfirmShown = false;
			this.toggleCreateGroupModal(true);
		}
	}

	@action onEditClick() {
		if (this.shouldShowEditConfirm() && !this.isEditConfirmShown) {
			this.isEditConfirmShown = true;
		} else {
			this.isEditConfirmShown = false;
			this.router.transitionTo('tickets.show.post-incident-report.edit');
		}
	}

	@action async onPublishClick() {
		if (this.shouldShowPublishConfirm() && !this.isPublishConfirmShown) {
			this.isPublishConfirmShown = true;
		} else {
			this.isPublishConfirmShown = false;
			await this.onStateChange(this.pirState.published, null);
			this.loadApprovalGroupList.perform();
		}
	}

	@action closeConfirmationModal() {
		this.isEditConfirmShown = false;
		this.isPublishConfirmShown = false;
		this.isUpdateApprovalConfirmShown = false;
	}

	@action
	async hideConfirmAndDeletePIR() {
		try {
			await this.model.destroyRecord({
				adapterOptions: { ticketId: this.ticketModel.displayId },
			});

			this.isDeleteConfirmShown = false;
			this.flashMessages.success(
				this.intl.t(
					'fs.tickets.post_incident_report.delete.delete_success_message'
				)
			);
			this.ticketModel.reload();
			this.router.transitionTo('tickets.show.index');
		} catch (error) {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}

	@action
	toggleSubjectFormModal(value) {
		this.showSubjectFormModal = value;
	}

	@action
	async onWithdrawRequest() {
		const url = this.intl.formatMessage(PIR_APPROVAL_API_URLS.CHAIN_CANCEL, {
			sourceModuleName: this.ticketModelType,
			sourceId: this.ticketModel.displayId,
			moduleName: this.modelType,
			id: this.model.id,
			approvalChainId: this.approvalChainId,
		});
		try {
			let response = await this.fetch.request(url, {
				method: 'PUT',
			});
			const approvalChain = response?.approval_chain;
			if (approvalChain) {
				this.updateApprovalChain(approvalChain);
				this.flashMessages.success(
					this.intl.t('fs.common.approval.approval_chain_rule_canceled')
				);
			}
		} catch (error) {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}

	@action
	updateApprovalStatus() {
		this.model.reload();
	}

	@action
	checkAndUpdateApprovalStatus(approvalStatus) {
		if (
			isPresent(approvalStatus) &&
			approvalStatus !== +this.model.approvalStatus
		) {
			this.updateApprovalStatus();
		}
	}

	@action
	updateApprovalChain(updatedChain) {
		this.approvalChainId = updatedChain.id;
		this.approvalService.pushApprovalsToStore([updatedChain]);
		if (this.approvalChains?.length) {
			const chainIndex = this.approvalChains.findIndex(
				(chain) => chain.id === updatedChain.id
			);

			if (chainIndex !== -1) {
				this.approvalChains[chainIndex] = updatedChain;
			} else {
				// If the chain doesn't exist (new chain), add it as the first chain
				this.approvalChains.unshift(updatedChain);
			}
		} else {
			this.approvalChains = [updatedChain];
		}

		this.approvalChains = this.formatApprovalChains(this.approvalChains);
		this.approvalsCount = this.getApprovalsCount();

		this.checkAndUpdateApprovalStatus(updatedChain.approval_status);
	}

	get isPublicUrlRestricted() {
		return this.currentAccount.publicUrlRestricted;
	}

	get selfApprovalDetails() {
		return getSelfRequestApprovals(this.store, this.model, this.currentUser);
	}

	get showApprovalAction() {
		return shouldShowApprovalAction(
			this.selfApprovalDetails,
			this.currentUser.isAssumedUser,
			this.restrictBusinessAgentAccess
		);
	}

	get showShareButton() {
		return (
			this.isPirPublished() &&
			this.canPerformAction
		);
	}

	@action
	editApprovalGroup(dropdown, group) {
		dropdown.actions.close();
		this.approvalGroupToEdit = group;
		this.showCreateGroupModal = true;
	}

	@action
	hasCancelApprovalPermission() {
		let hasAdminTasks = this.currentUser.hasAbility('admin_tasks');
		return hasAdminTasks || this.canPerformAction;
	}

	@action
	formatApprovalChains(approvalChains) {
		// Use the shared utility function, passing intl and dateTimeFormat
		return approvalChains.map((chain) =>
			updateApprovalChainStatusMessage(
				chain,
				this.intl,
				this.dateTimeFormat.bind(this),
				this.model
			)
		);
	}

	@action
	editEntityAllowed() {
		return this.canPerformAction;
	}

	getApprovalsCount() {
		return getApprovalsCount(this.approvalChains);
	}

	dateTimeFormat(dateTime) {
		let format = this.dateTimeFormats.getFormat['dateTimeAtWithoutSecsAt'];
		format = format.replace(' YYYY', '');
		return TimeUtil.formatDate(dateTime, format, this.moment);
	}

	willDestroy() {
		super.willDestroy(...arguments);
		this.approvalService.resetUpdateHandler();
		if (this.currentAccount.systemUser?.id) {
			this.store
				.peekRecord('agent', this.currentAccount.systemUser?.id)
				?.unloadRecord();
		}
	}
}
