import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import TimeUtil from 'freshservice/utils/time-util';
import { JOURNEY_APPROVAL_API_URLS } from 'freshservice/constants/journeys/approval-api-urls';
import {
  APPROVAL_CHAIN_TYPES_ARRAY,
  APPROVAL_KEY_BY_ID,
  APPROVAL_ID_BY_KEY,
  APPROVAL_ID_BY_TYPE,
  APPROVED_REJECTED_STATUSES,
  CHAIN_STATUS_MESSAGES,
  GROUP_STATUS_MESSAGES,
  PEER_APPROVAL_STATUS_MESSAGES,
  SYSTEM_PEER_APPROVAL_STATUS_MESSAGES,
} from 'freshservice/constants/common/approvals';

export default class ApprovalEntityComponent extends Component {
  @service fetch;
  @service intl;
  @service currentUser;
  @service currentAccount;
  @service workspaces;
  @service moment;
  @service dateTimeFormats;
  @service('approval') approvalService;

  @tracked approvalChainData = null;
  @tracked fetchError = null;
  @tracked chainHeaderText = '';
  @tracked chainHeaderSubtext = '';

  get permissionWorkspaceId() {
    const jr = this.args.journeyRequest;
    return jr?.workspaceId ?? jr?.workspace_id ?? null;
  }

  get workspace() {
    const id = this.permissionWorkspaceId;
    return id != null ? this.workspaces.getWorkspaceObjectById(id) : null;
  }

  constructor(owner, args) {
    super(owner, args);
    this.approvalService.setUpdateHandler((updatedChain) => {
      this.updateApprovalGroupList(updatedChain);
    });
    if (args.journeyRequestId && args.activityId) {
      this.loadApprovalChain.perform();
    }
  }

  willDestroy() {
    super.willDestroy?.(...arguments);
    this.approvalService.resetUpdateHandler();
  }

  get journeyRequestId() {
    return this.args.journeyRequestId;
  }

  get activityId() {
    return this.args.activityId;
  }

  @(task(function* () {
    this.fetchError = null;
    if (!this.journeyRequestId || !this.activityId) return;
    try {
      const url = `journeys/requests/${this.journeyRequestId}/activities/${this.activityId}/approval_chain`;
      const response = yield this.fetch.request(url, { method: 'GET' }, '', 'journey');
      const raw = response?.approval_chain;
      const chain = Array.isArray(raw) ? raw[0] : raw;
      if (chain?.approval_groups?.length) {
        this.approvalService.pushApprovalsToStore([chain]);
        this.approvalChainData = this.normalizeChainForDisplay(chain);
        this.updateChainHeaderFromChain(this.approvalChainData);
      } else {
        this.approvalChainData = chain ? this.normalizeChainForDisplay(chain) : null;
        if (this.approvalChainData) {
          this.updateChainHeaderFromChain(this.approvalChainData);
        } else {
          this.setDefaultChainHeader();
        }
      }
    } catch (err) {
      this.fetchError = err;
      this.approvalChainData = null;
      this.setDefaultChainHeader();
    }
  }).drop()) loadApprovalChain;

  get approvalChain() {
    return this.approvalChainData ?? null;
  }

  updateChainHeaderFromChain(chain) {
    if (!chain) {
      this.setDefaultChainHeader();
      return;
    }
    if (chain.statusMessage) {
      this.chainHeaderText = this.intl.t(chain.statusMessage);
      this.chainHeaderSubtext = '';
    } else {
      this.chainHeaderText = this.intl.t('fs.common.approval.approve_when');
      const typeKey = APPROVAL_CHAIN_TYPES_ARRAY.find((o) => o.id === chain.approval_type)?.value ?? 'fs.common.approval.approval_chain_rules.everyone';
      this.chainHeaderSubtext = this.intl.t(typeKey);
    }
  }

  setDefaultChainHeader() {
    this.chainHeaderText = this.intl.t('fs.common.approval.approve_when');
    this.chainHeaderSubtext = this.intl.t('fs.common.approval.approval_chain_rules.everyone');
  }

  get approvalGroups() {
    return this.approvalChainData?.approval_groups ?? [];
  }

  dateTimeFormat(dateTime) {
    if (!dateTime) return '';
    let format = this.dateTimeFormats.getFormat['dateTimeAtWithoutSecsAt'];
    format = format ? format.replace(' YYYY', '') : 'MMM D, h:mm A';
    return TimeUtil.formatDate(dateTime, format, this.moment);
  }

  handleApprovalGroup(group, chain, chainStatusKey) {
    const chainMetaDetails = chain.approval_chain_meta?.response_details || {};
    const groupStatusKey = APPROVAL_KEY_BY_ID[group.approval_status];

    if (APPROVED_REJECTED_STATUSES.includes(groupStatusKey) || groupStatusKey === 'cancelled') {
      group.statusMessage = this.intl.t(GROUP_STATUS_MESSAGES[groupStatusKey], {
        timestamp: this.dateTimeFormat(group.updated_at),
      });
    } else if (APPROVED_REJECTED_STATUSES.includes(chainStatusKey)) {
      const approvalMessageKey = chainStatusKey === 'approved' ? 'already_approved' : 'already_rejected';
      const firstResponderGroup = (chain.approval_groups || []).find(
        (g) => g.id === chainMetaDetails.first_responder_id
      );
      group.statusMessage = this.intl.t(GROUP_STATUS_MESSAGES[approvalMessageKey][chain.approval_type], {
        timestamp: this.dateTimeFormat(chainMetaDetails.response_time),
        groupName: firstResponderGroup?.name ?? '',
      });
    }
  }

  handleIndividualApproval(approval, group, groupStatusKey, chain) {
    const groupMetaDetails = group.approval_group_meta?.response_details || {};
    if (approval.status?.id !== APPROVAL_ID_BY_KEY['peer_responded']) return;

    if (APPROVED_REJECTED_STATUSES.includes(groupStatusKey)) {
      const firstResponderId = groupMetaDetails.first_responder_id;
      const firstResponder = (group.approvals || []).find(
        (a) => (a.member?.get?.('id') ?? a.member?.id ?? a.member_id) === String(firstResponderId)
      );
      let majorityResponded = false;
      if (group.approval_type === APPROVAL_ID_BY_TYPE['majority']) {
        const groupMembersCount = (group.approvals || []).length;
        const groupApprovedRejectedCount = (group.approvals || []).filter(
          (a) => a.status?.id === APPROVAL_ID_BY_KEY[groupStatusKey]
        ).length;
        majorityResponded = groupApprovedRejectedCount > groupMembersCount / 2;
      }

      const personName = firstResponder?.member?.get?.('name') ?? firstResponder?.member?.name ?? firstResponder?.memberName ?? '';

      approval.statusMessage = (firstResponder || majorityResponded)
        ? this.intl.t(PEER_APPROVAL_STATUS_MESSAGES[groupStatusKey][group.approval_type], {
            timestamp: this.dateTimeFormat(groupMetaDetails.response_time),
            personName,
          })
        : this.intl.t(SYSTEM_PEER_APPROVAL_STATUS_MESSAGES[groupStatusKey]);
      approval.approvalLevelStatus = group.approval_status;
    } else if (group.statusMessage) {
      approval.statusMessage = group.statusMessage;
      approval.approvalLevelStatus = chain.approval_status;
    }
  }

  normalizeChainForDisplay(chain) {
    const chainStatusKey = APPROVAL_KEY_BY_ID[chain.approval_status];
    if (APPROVED_REJECTED_STATUSES.includes(chainStatusKey)) {
      chain.statusMessage = CHAIN_STATUS_MESSAGES[chainStatusKey]?.[chain.approval_type];
    } else if (chainStatusKey === 'cancelled') {
      chain.statusMessage = CHAIN_STATUS_MESSAGES.cancelled;
    }

    (chain.approval_groups || []).forEach((group) => {
      this.handleApprovalGroup(group, chain, chainStatusKey);
      (group.approvals || []).forEach((approval) => {
        if (approval.last_reminded_at !== undefined) approval.lastRemindedAt = approval.last_reminded_at;
        if (approval.member_id !== undefined) approval.memberId = approval.member_id;
        if (approval.user_id !== undefined) approval.userId = approval.user_id;
        this.handleIndividualApproval(approval, group, APPROVAL_KEY_BY_ID[group.approval_status], chain);
      });
    });
    return chain;
  }

  get model() {
    return {
      id: this.journeyRequestId,
      displayId: this.activityId,
      archived: false,
    };
  }

  get modelType() {
    return 'journeys';
  }

  get moduleName() {
    return 'journeys';
  }

  get hasEditApprovalGroupPermission() {
    return false;
  }

  get hasCancelApprovalPermission() {
    return () => {
      return this.currentUser.hasAbility('edit_journey_requests');
    };
  }

  get editEntityAllowed() {
    return () => {
      return this.currentUser.hasAbility('edit_journey_requests');
    };
  }

  @action
  updateApprovalGroupList(updatedChainOrApproval) {
    if (!updatedChainOrApproval) return;
    const isSingleApproval =
      !Array.isArray(updatedChainOrApproval) &&
      updatedChainOrApproval &&
      !updatedChainOrApproval.approval_groups;
    if (isSingleApproval) return;
    const chain = Array.isArray(updatedChainOrApproval) ? updatedChainOrApproval[0] : updatedChainOrApproval;
    if (chain?.approval_groups?.length) {
      this.approvalService.pushApprovalsToStore([chain]);
      this.approvalChainData = this.normalizeChainForDisplay(chain);
      this.updateChainHeaderFromChain(this.approvalChainData);
    } else {
      this.approvalChainData = chain ? this.normalizeChainForDisplay(chain) : null;
      if (this.approvalChainData) {
        this.updateChainHeaderFromChain(this.approvalChainData);
      } else {
        this.setDefaultChainHeader();
      }
    }
  }

  // Edit approval group not supported for journey; menu hidden via hasEditApprovalGroupPermission.
  get editApprovalGroup() {
    return () => {};
  }

  /** No-op; chain is updated via approvalService.updateCallback when API returns approval_chain on approve/reject. */
  get updateApprovalStatus() {
    return () => {};
  }

  get isPublicUrlRestricted() {
    return this.currentAccount.publicUrlRestricted;
  }

  get restrictBusinessAgentAccess() {
    return this.currentUser.isBusinessAgent && !this.workspace?.businessWorkspace;
  }

  get apiOverrides() {
    return {
      urls: JOURNEY_APPROVAL_API_URLS,
      params: {
        journeyRequestId: this.journeyRequestId,
        activityId: this.activityId,
      },
    };
  }
}
