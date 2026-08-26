function processApprovalDetails(approverDetails) {
    if (!approverDetails) return approverDetails;
    if (approverDetails.approvals[0]) {
        var firstResponder = approverDetails.approvals[0]['approval'];
    }
    var memberDetails = approverDetails.member_details;
    var chainDetails = approverDetails.chain_details;
    var approvalGroupsMap = Object.fromEntries(chainDetails.approval_groups.map(group => [group.id, group]));
    approverDetails.approvals.forEach(function (approval) {
        processIndividualApproval(approval, firstResponder, memberDetails, chainDetails, approvalGroupsMap);
    });
    return approverDetails;
}

function processIndividualApproval(approval, firstResponder, memberDetails, chainDetails, approvalGroupsMap) {
    var approver = approval.approval;
    if (APPROVALS_STATUSES[approver.approval_status] === 'peer_responded') {
        handlePeerResponded(approver, approvalGroupsMap, chainDetails, memberDetails, firstResponder);
    } else {
        approver['requestedOn'] = I18n.t('portal.pending_approvals_list.' + APPROVALS_STATUSES[approver.approval_status] + '_on', { responded_at: DateUtils.format(approver.updated_at, "dateTimeWithoutSecsAt", true) })
    }
    approver['name'] = memberDetails[approver.member_id]['name'];
    approver['avatar_url'] = memberDetails[approver.member_id]['avatar_url'];
    if (FEATURES.parallel_approvals) {
        var group = approvalGroupsMap[approver.approval_set_id];
        approver['groupName'] = group.name;
    }
}

function handlePeerResponded(approver, approvalGroupsMap, chainDetails, memberDetails, firstResponder) {
    if (FEATURES.parallel_approvals) {
        // When parallel_approvals is enabled, for peer responded, we get "approved by" details from chain_details meta
        var group = approvalGroupsMap[approver.approval_set_id];
        var responderDetails = getResponderDetails(group, chainDetails, approvalGroupsMap, memberDetails);
        setApproverMessage(approver, responderDetails.responderName, responderDetails.responderUpdatedAt, responderDetails.responderStatus);
    } else {
        if (APPROVALS_STATUSES[firstResponder.approval_status] === 'approved') {
            if (APPROVALS_STATUSES[approver.approval_type] === 'majority') {
                approver['requestedOn'] = I18n.t('portal.pending_approvals_list.approved_by_majority', { responded_at: DateUtils.format(firstResponder.updated_at, "dateTimeWithoutSecsAt", true) })
            } else {
                approver['requestedOn'] = I18n.t('portal.pending_approvals_list.already_approved', { user: memberDetails[firstResponder.member_id]["name"], responded_at: DateUtils.format(firstResponder.updated_at, "dateTimeWithoutSecsAt", true) })
            }
        } else {
            if (APPROVALS_STATUSES[approver.approval_type] === 'majority') {
                approver['requestedOn'] = I18n.t('portal.pending_approvals_list.rejected_by_majority', { responded_at: DateUtils.format(firstResponder.updated_at, "dateTimeWithoutSecsAt", true) })
            } else {
                approver['requestedOn'] = I18n.t('portal.pending_approvals_list.already_rejected', { user: memberDetails[firstResponder.member_id]["name"], responded_at: DateUtils.format(firstResponder.updated_at, "dateTimeWithoutSecsAt", true) })
            }
        }
    }
}

function getResponderDetails(group, chainDetails, approvalGroupsMap, memberDetails) {
    var responderUpdatedAt, responderName, responderStatus;
    if (APPROVALS_STATUSES[group.status] === 'peer_responded') {
        // Group is peer responded (approved/rejected by another group)
        var approvingGroup = approvalGroupsMap[chainDetails.response_details.first_responder_id];
        responderName = approvingGroup.name;
        responderUpdatedAt = chainDetails.response_details.response_time;
        responderStatus = approvingGroup.status;
    } else {
        // Approved/rejected by another member in own group
        var firstResponderId = group.response_details.first_responder_id;
        var approvingMember = firstResponderId ? memberDetails[firstResponderId] : null;
        responderName = approvingMember ? approvingMember.name : '';
        responderUpdatedAt = group.response_details.response_time;
        responderStatus = group.status;
    }

    return { responderName: responderName, responderUpdatedAt: responderUpdatedAt, responderStatus: responderStatus };
}

function setApproverMessage(approver, responderName, responderUpdatedAt, responderStatus) {
    if (!responderName) {
        approver['requestedOn'] = I18n.t('portal.pending_approvals_list.' + APPROVALS_STATUSES[responderStatus] + '_on', { responded_at: DateUtils.format(responderUpdatedAt, "dateTimeWithoutSecsAt", true) });
    } else {
        if (APPROVALS_STATUSES[responderStatus] === 'approved') {
            approver['requestedOn'] = I18n.t('portal.pending_approvals_list.already_approved', { user: responderName, responded_at: DateUtils.format(responderUpdatedAt, "dateTimeWithoutSecsAt", true) });
        } else {
            approver['requestedOn'] = I18n.t('portal.pending_approvals_list.already_rejected', { user: responderName, responded_at: DateUtils.format(responderUpdatedAt, "dateTimeWithoutSecsAt", true) })
        }
    }
}