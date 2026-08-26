import { PIR_STATE } from 'freshservice/constants/post-incident-report';
import {
	APPROVAL_KEY_BY_ID,
	APPROVED_REJECTED_STATUSES,
	CHAIN_STATUS_MESSAGES,
	GROUP_STATUS_MESSAGES,
	APPROVAL_ID_BY_TYPE,
	APPROVAL_ID_BY_KEY,
	PEER_APPROVAL_STATUS_MESSAGES,
	SYSTEM_PEER_APPROVAL_STATUS_MESSAGES,
} from 'freshservice/constants/common/approvals';

/**
 * Applies human-readable status messages to an approval chain and its groups.
 *
 * Responsibilities:
 * - Determine the correct status message for the chain based on the PIR state,
 *   approval status, and chain status.
 * - Handle special cases (e.g., draft PIR with cancelled approvalStatus while
 *   chain is still active).
 * - Propagate status details down to each approval group.
 *
 * @param {Object} chain - The approval chain object to update.
 * @param {Object} intl - Ember Intl service for translations.
 * @param {Function} dateTimeFormat - Utility for formatting timestamps.
 * @param {Object} model - The PIR model containing state and approvalStatus.
 * @returns {Object} chain - The enriched chain with status messages attached.
 */
export function updateApprovalChainStatusMessage(
	chain,
	intl,
	dateTimeFormat,
	model
) {
	const chainStatusKey = APPROVAL_KEY_BY_ID[chain.approval_status];
	const { state, approvalStatus } = model || {};
	// Special case: draft PIR with cancelled approvalStatus, but chain not cancelled(chain.approval_status !== APPROVAL_ID_BY_KEY['cancelled'])
	const isPirCancelled =
		state === PIR_STATE.draft &&
		approvalStatus === APPROVAL_ID_BY_KEY['cancelled'] &&
		chain.approval_status !== APPROVAL_ID_BY_KEY['cancelled'];

	if (isPirCancelled || chainStatusKey === 'cancelled') {
		chain.statusMessage =
			CHAIN_STATUS_MESSAGES.pir_cancelled_due_to_group_cancellations_or_report_edits;
	} else if (APPROVED_REJECTED_STATUSES.includes(chainStatusKey)) {
		chain.statusMessage =
			CHAIN_STATUS_MESSAGES[chainStatusKey]?.[chain.approval_type];
	}

	chain.approval_groups.forEach((group) => {
		updateApprovalGroupStatusMessage(
			group,
			chain,
			chainStatusKey,
			intl,
			dateTimeFormat
		);
	});

	return chain;
}

/**
 * Updates the approval group's status message based on:
 *  - Its own status (approved, rejected, cancelled)
 *  - The overall chain status (e.g., "Already approved by group X")
 *
 * Also propagates updates to each individual approval within the group.
 *
 * Examples of messages:
 *  - "Already approved by 'Group 3' group on {timestamp}"
 *  - "Already rejected by majority of the groups on {timestamp}"
 */
export function updateApprovalGroupStatusMessage(
	group,
	chain,
	chainStatusKey,
	intl,
	dateTimeFormat
) {
	const chainMetaDetails = chain.approval_chain_meta.response_details;
	const groupStatusKey = APPROVAL_KEY_BY_ID[group.approval_status];

	if (
		APPROVED_REJECTED_STATUSES.includes(groupStatusKey) ||
		groupStatusKey === 'cancelled'
	) {
		group.statusMessage = intl.t(GROUP_STATUS_MESSAGES[groupStatusKey], {
			timestamp: dateTimeFormat(group.updated_at),
		});
	} else if (APPROVED_REJECTED_STATUSES.includes(chainStatusKey)) {
		const approvalMessageKey =
			chainStatusKey === 'approved' ? 'already_approved' : 'already_rejected';
		group.statusMessage = intl.t(
			GROUP_STATUS_MESSAGES[approvalMessageKey][chain.approval_type],
			{
				timestamp: dateTimeFormat(chainMetaDetails.response_time),
				groupName: chain.approval_groups.find(
					(g) => g.id === chainMetaDetails.first_responder_id
				)?.name,
			}
		);
	}

	group.approvals.forEach((approval) => {
		updateIndividualApprovalStatusMessage(
			approval,
			group,
			groupStatusKey,
			chain,
			intl,
			dateTimeFormat
		);
	});
}

/**
 * Updates the status message for a single approval within a group.
 *
 * Logic includes:
 *  - If the group has already reached an approval/rejection outcome,
 *    determine whether it was due to a first responder or majority.
 *  - Builds context-specific messages like:
 *      "Already approved by John Doe on {timestamp}"
 *      "Already rejected by majority in this group on {timestamp}"
 *  - Falls back to the group or chain status when applicable.
 *
 * Also sets the `approvalLevelStatus` to reflect the group/chain outcome.
 */
export function updateIndividualApprovalStatusMessage(
	approval,
	group,
	groupStatusKey,
	chain,
	intl,
	dateTimeFormat
) {
	const groupMetaDetails = group.approval_group_meta.response_details;

	if (approval.status.id === APPROVAL_ID_BY_KEY['peer_responded']) {
		if (APPROVED_REJECTED_STATUSES.includes(groupStatusKey)) {
			const firstResponder = group.approvals.find(
				(a) =>
					a.member.get('id') === String(groupMetaDetails.first_responder_id)
			);
			let majorityResponded = false;
			if (group.approval_type === APPROVAL_ID_BY_TYPE['majority']) {
				const groupMembersCount = group.approvals.length;
				const groupApprovedRejectedCount = group.approvals.filter((a) => {
					return a.status.id === APPROVAL_ID_BY_KEY[groupStatusKey];
				}).length;
				majorityResponded = groupApprovedRejectedCount > groupMembersCount / 2;
			}

			approval.statusMessage =
				firstResponder || majorityResponded
					? intl.t(
							PEER_APPROVAL_STATUS_MESSAGES[groupStatusKey][
								group.approval_type
							],
							{
								timestamp: dateTimeFormat(groupMetaDetails.response_time),
								personName: firstResponder?.member.get('name'),
							}
					  )
					: intl.t(SYSTEM_PEER_APPROVAL_STATUS_MESSAGES[groupStatusKey]);
			approval.approvalLevelStatus = group.approval_status;
		} else if (group.statusMessage) {
			approval.statusMessage = group.statusMessage;
			approval.approvalLevelStatus = chain.approval_status;
		}
	}
}

export function getSelfRequestApprovals(store, model, currentUser) {
	return store
		.peekAll('approval')
		.filter(
			(approval) =>
				approval.postIncidentReportId == model?.id &&
				approval.memberId === currentUser.userId &&
				approval.status?.id === APPROVAL_ID_BY_KEY['requested']
		);
}

export function shouldShowApprovalAction(
	requestApprovals,
	isAssumedUser,
	restrictBusinessAgentAccess
) {
	return (
		!isAssumedUser &&
		!restrictBusinessAgentAccess &&
		requestApprovals?.length > 0
	);
}

// Returns total number of approvals in all chains
export function getApprovalsCount(approvalChains) {
	if (!Array.isArray(approvalChains)) return 0;
	return approvalChains.reduce((total, chain) => {
		return (
			total +
			(Array.isArray(chain.approval_groups)
				? chain.approval_groups.reduce((groupTotal, group) => {
						return (
							groupTotal +
							(Array.isArray(group.approvals) ? group.approvals.length : 0)
						);
				  }, 0)
				: 0)
		);
	}, 0);
}
