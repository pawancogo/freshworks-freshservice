import Component from '@glimmer/component';
import { action, set } from '@ember/object';
import { isPresent } from '@ember/utils';
import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { getOwner } from '@ember/application';
import { pluralize } from 'ember-inflector';
import TimeUtil from 'freshservice/utils/time-util';
import {
    API_URLS,
    APPROVAL_TYPE_BY_ID,
    APPROVAL_ID_BY_TYPE,
    APPROVAL_ID_BY_KEY,
    APPROVAL_KEY_BY_ID,
    APPROVED_REJECTED_STATUSES,
    CHAIN_STATUS_MESSAGES,
    GROUP_STATUS_MESSAGES,
    PEER_APPROVAL_STATUS_MESSAGES,
    SYSTEM_PEER_APPROVAL_STATUS_MESSAGES
} from 'freshservice/constants/common/approvals';
import { TICKET_STATUS_KEY_BY_VALUE } from 'freshservice/constants/ticket';
import { CHANGE_STATUS_ID_BY_VALUE } from 'freshservice/constants/changes/common';
import { getBRSupportedModules } from 'freshservice/constants/business-rule-executor';

const ENTITY_STATUS_MAPPING = {
  'ticket': {
    closed: TICKET_STATUS_KEY_BY_VALUE["CLOSED"],
    resolved: TICKET_STATUS_KEY_BY_VALUE["RESOLVED"],
    permission: 'edit_ticket_properties',
    cancelApprovalPermission: 'cancel_ticket_approvals',
    editApprovalGroupPermission: 'edit_ticket_approval_groups',
    editApprovalChainPermission: 'edit_ticket_approval_chains'
  },
  'change': {
    closed: CHANGE_STATUS_ID_BY_VALUE["CLOSED"],
    permission: 'edit_changes',
    deletePermission: 'delete_changes',
    cancelApprovalPermission: 'cancel_change_approvals',
    editApprovalGroupPermission: 'edit_change_approval_groups',
    editApprovalChainPermission: 'edit_change_approval_chains'
  }
}

export default class EntityDetailsApprovalsComponent extends Component {
    @service intl;
    @service store;
    @service moment;
    @service currentUser;
    @service currentAccount;
    @service flashMessages;
    @service fetch;
    @service dateTimeFormats;
    @service('approval') approvalService;

    @tracked groupedApprovals;
    @tracked approvalChains;
    @tracked approvalsCount = 0;
    @tracked showCreateModal = false;
    @tracked showCABCreateModal = false;
    @tracked isCabApproval = false;
    @tracked brApprovalState = this.defaultApprovalState();
    @tracked approvalType;
    @tracked triggerableApprovalLevel;
    @tracked serviceOwners = [];
    @tracked showCreateGroupModal = false;
    @tracked approvalGroupToEdit;

    constructor() {
      super(...arguments);
      if (this.hasParallelApprovalsFeature) {
        this.loadApprovalGroupList.perform();
        this.approvalService.setUpdateHandler(this.updateApprovalChain);
      } else {
        this.loadApprovalList.perform();
      }
    }

    get model() {
        return this.args.model || this.args.parentModel;
    }

    get modelType() {
      return pluralize(this.args.moduleName);
    }

    get isChangeModule() {
      return this.args.moduleName === 'change';
    }

    get entityService() {
      return getOwner(this).lookup(`service:${pluralize(this.args.moduleName)}`) || null;
    }

    get hasParallelApprovalsFeature() {
      return this.currentAccount.hasTempFeature('parallel_approvals');
    }

    defaultApprovalState() {
      const hasBRSupport = this.currentAccount.hasFeature('business_rules') && getBRSupportedModules(this.currentAccount).includes(this.args.moduleName);
      if (hasBRSupport && !this.model.isBRExecuted) {
        // when we have the BR support and didn't execute the BR still, then we can hide the approval request by default.
        // This is due to, in some situation the delay might happens for BR execution. In that case if we
        // hide the appovals through BR, but it will still visible before BR exection happens.
        set(this.model, 'hideApprovalBtnForBR', true);
        return { name: 'approval_request', hidden: true };
      }
      return this.model.brFieldStates?.approval_request || {};
    }

    @(task(function* () {
        yield this.model.fetchApprovals().then((response) => {
            this.store.pushPayload({ approvals: response.approvals });
            let approvals = this.store.peekAll('approval').filterBy(`${this.args.moduleName}Id`, this.model.displayId).sortBy('id');

            this.approvalsCount = approvals.length;
            this.groupedApprovals = this.groupApprovalsByLevel(approvals);

            // Meta data for Approval creation.
            let meta = response.meta;
            // everyone is default initial type
            this.approvalType = meta?.approval_type || APPROVAL_ID_BY_TYPE['everyone'];
            // 1 here is default level value i.e., Level 1
            this.triggerableApprovalLevel = meta?.triggerable_level || 1;
        });
    }).drop()) loadApprovalList;

    @(task(function* () {
      const url = this.intl.formatMessage(API_URLS.APPROVAL_CHAIN, { moduleName: pluralize(this.args.moduleName), displayId: this.model.displayId });
      let resp = yield this.fetch.request(url, { method: 'GET' });
      if (resp) {
        const approvalChains = resp.approval_chains;
        this.approvalService.pushApprovalsToStore(approvalChains);
        this.approvalChains = this.formatApprovalChains(approvalChains);
        this.approvalsCount = this.getApprovalsCount();
      }
    }).drop()) loadApprovalGroupList;

    @action
    updateApprovalChain(updatedChain) {
      this.approvalService.pushApprovalsToStore([updatedChain]);
      const chainIndex = this.approvalChains.findIndex(chain => chain.id === updatedChain.id);

      if (chainIndex !== -1) {
        this.approvalChains[chainIndex] = updatedChain;
      } else {
        // If the chain doesn't exist (new chain), add it as the first chain
        this.approvalChains.unshift(updatedChain);
      }

      this.approvalChains = this.formatApprovalChains(this.approvalChains);
      this.updateApprovalsCount();

      this.checkAndUpdateApprovalStatus(updatedChain.approval_status);
    }

    @action
    formatApprovalChains(approvalChains) {
      return approvalChains.map(chain => this.handleApprovalChain(chain)); // Iterate through CHAINS
    }

    /**
     * For setting Chain status messages like "Approved since all groups have approved"
     * or "Rejected since the first responding group has rejected" and so on
     */
    handleApprovalChain(chain) {
      const chainStatusKey = APPROVAL_KEY_BY_ID[chain.approval_status];

      // Set message at chain level
      if (APPROVED_REJECTED_STATUSES.includes(chainStatusKey)) {
        chain.statusMessage = CHAIN_STATUS_MESSAGES[chainStatusKey][chain.approval_type];
      } else if (chainStatusKey === 'cancelled') {
        chain.statusMessage = CHAIN_STATUS_MESSAGES[chainStatusKey];
      }

      chain.approval_groups.forEach(group => { // Iterate through GROUPS in the CHAIN
        this.handleApprovalGroup(group, chain, chainStatusKey);
      });

      return chain;
    }

    /**
     * For setting Group status messages like "Already approved by 'Group 3' group on {timestamp}"
     * or "Already rejected by majority of the groups on {timestamp}" and so on
     */
    handleApprovalGroup(group, chain, chainStatusKey) {
      // Set message at group level
      const chainMetaDetails = chain.approval_chain_meta.response_details;
      const groupStatusKey = APPROVAL_KEY_BY_ID[group.approval_status];

      if (APPROVED_REJECTED_STATUSES.includes(groupStatusKey) || groupStatusKey === 'cancelled') {
        // Group is approved/rejected/cancelled
        group.statusMessage = this.intl.t(GROUP_STATUS_MESSAGES[groupStatusKey], {
          timestamp: this.dateTimeFormat(group.updated_at)
        });
      } else if (APPROVED_REJECTED_STATUSES.includes(chainStatusKey)) {
        // If the group is not approved/rejected/cancelled but the chain is approved/rejected,
        // we need to take details from chain level
        const approvalMessageKey = chainStatusKey === 'approved' ? 'already_approved' : 'already_rejected';
        group.statusMessage = this.intl.t(GROUP_STATUS_MESSAGES[approvalMessageKey][chain.approval_type], {
          timestamp: this.dateTimeFormat(chainMetaDetails.response_time),
          groupName: chain.approval_groups.find(g => g.id === chainMetaDetails.first_responder_id)?.name
        });
      }

      group.approvals.forEach(approval => { // Iterate through APPROVALS in the GROUP
        this.handleIndividualApproval(approval, group, groupStatusKey, chain);
      });
    }

    /**
     * For setting individual status messages like "Already approved by John Doe on {timestamp}"
     * or "Already rejected by majority in this group on {timestamp}"
     */
    handleIndividualApproval(approval, group, groupStatusKey, chain) {
      // Set message at approver level
      const groupMetaDetails = group.approval_group_meta.response_details;

      if (approval.status.id === APPROVAL_ID_BY_KEY['peer_responded']) {
        // For peer responded approvals
        if (APPROVED_REJECTED_STATUSES.includes(groupStatusKey)) {
          // Approval is peer_responded and the group is approved/rejected
          const firstResponder = group.approvals.find(
            a => a.member.get('id') === String(groupMetaDetails.first_responder_id)
          );
          let majorityResponded = false;
          if (group.approval_type === APPROVAL_ID_BY_TYPE['majority']) {
            const groupMembersCount = group.approvals.length;
            const groupApprovedRejectedCount = group.approvals.filter(a => {
              return a.status.id === APPROVAL_ID_BY_KEY[groupStatusKey];
            }).length;
            majorityResponded = groupApprovedRejectedCount > groupMembersCount / 2;
          }

          approval.statusMessage = (firstResponder || majorityResponded)
            ? this.intl.t(PEER_APPROVAL_STATUS_MESSAGES[groupStatusKey][group.approval_type], {
              timestamp: this.dateTimeFormat(groupMetaDetails.response_time),
              personName: firstResponder?.member.get('name')
            })
            : this.intl.t(SYSTEM_PEER_APPROVAL_STATUS_MESSAGES[groupStatusKey]);
          approval.approvalLevelStatus = group.approval_status;
        } else if (group.statusMessage) {
          // Approval is peer_responded and the group is not approved/rejected, but the chain is approved/rejected
          approval.statusMessage = group.statusMessage;
          approval.approvalLevelStatus = chain.approval_status;
        }
      }
    }

    @action
    updateApprovalsCount() {
      const newApprovalsCount = this.getApprovalsCount();
      const countDifference = newApprovalsCount - this.approvalsCount;

      if (countDifference > 0) {
        this.args.updateTabCount(countDifference);
      }

      this.approvalsCount = newApprovalsCount;
    }

    @action
    updateList(approvalType) {
        this.approvalType = approvalType;
        let prevCount = this.approvalsCount;
        let approvals = this.store.peekAll('approval').filterBy(`${this.args.moduleName}Id`, this.model.displayId).sortBy('id');
        this.approvalsCount = approvals.length;
        this.groupedApprovals = this.groupApprovalsByLevel(approvals);

        if((this.approvalsCount - prevCount) > 0) {
            this.args.updateTabCount(this.approvalsCount - prevCount);
        }
        this.updateApprovalStatus(APPROVAL_ID_BY_KEY['requested']);
    }

    // To group approvals list by its level.
    groupApprovalsByLevel(approvals) {
        let groupedResults = approvals.reduce((res, approval) => {
            let levelId = approval.levelId;
            if(res[levelId])
                res[levelId].push(approval);
            else
                res[levelId] = [ approval ];
            return res;
        }, {});
        return groupedResults;
    }

    // returns count of non cancelled approvals in the list passed.
    countNonCancelled(approvals) {
        let count = 0;
        approvals.forEach(function(app) {
            if(app.status.id !== APPROVAL_ID_BY_KEY['cancelled'])
                count = count + 1;
        });
        return count;
    }

    getApprovalsCount() {
      return this.approvalChains.reduce((total, chain) => {
        return total + chain.approval_groups.reduce((groupTotal, group) => {
          return groupTotal + group.approvals.length;
        }, 0);
      }, 0);
    }

    get allowApprovalCreation() {
      const canEdit = this.hasParallelApprovalsFeature ? this.hasEditApprovalGroupPermission : this.editEntityAllowed();
      let allowed = canEdit && !this.closedEntity && !this.resolvedEntity && !this.model.deleted;

      if(this.args.moduleName === 'change') {
        return allowed && this.entityService.isCABApprovalLocked === false;
      }

      return allowed;
    }

    get isPublicUrlRestricted() {
        return this.currentAccount.publicUrlRestricted;
    }

    get closedEntity() {
      return this.model.currentStatus === ENTITY_STATUS_MAPPING[this.args.moduleName].closed;
    }

    get resolvedEntity() {
      return this.model.currentStatus === ENTITY_STATUS_MAPPING[this.args.moduleName].resolved;
    }

    get hasEditApprovalGroupPermission() {
      return this.currentUser.hasScopedAbilities([ENTITY_STATUS_MAPPING[this.args.moduleName].editApprovalGroupPermission], this.model);
    }

    get hasEditApprovalChainPermission() {
      return this.currentUser.hasScopedAbilities([ENTITY_STATUS_MAPPING[this.args.moduleName].editApprovalChainPermission], this.model);
    }

    @action
    editEntityAllowed() {
      return this.currentUser.hasScopedAbilities([ENTITY_STATUS_MAPPING[this.args.moduleName].permission], this.model);
    }

  @action
  hasCancelApprovalPermission() {
    let module = this.args.moduleName;
    let hasAdminTasks = this.currentUser.hasAbility('admin_tasks');

    if (module === 'ticket') { // for ticket module non admin user can cancel approval if he have cancel_ticket_approvals privilege
      let hasPrivilege = this.currentUser.hasScopedAbilities([ENTITY_STATUS_MAPPING[this.args.moduleName].cancelApprovalPermission], this.model);
      return hasAdminTasks || hasPrivilege;
    } else if (module === 'change') { // for change module non admin user can cancel approval if he have delete privilege
      let hasPermission = this.currentUser.hasScopedAbilities([ENTITY_STATUS_MAPPING[this.args.moduleName].deletePermission], this.model);
      if (this.hasParallelApprovalsFeature) {
        // non admin user can cancel approval if they have cancel_change_approvals privilege
        return this.currentUser.hasScopedAbilities([ENTITY_STATUS_MAPPING[this.args.moduleName].cancelApprovalPermission], this.model);
      }
      return hasAdminTasks || hasPermission;
    }
  }

    @action
    applyBrStates() {
        this.brApprovalState = this.model.brFieldStates?.approval_request || {};
    }

    // Frames header for each approval level based on type
    @action
    approvalLevelHeader(approvals) {
        let approve = approvals[0];
        let nonCancelled = this.countNonCancelled(approvals);
        let approvalType = (approve.type && approve.type.id) ? APPROVAL_TYPE_BY_ID[approve.type.id] : 'everyone';
        let approvalNote = approvalType === APPROVAL_TYPE_BY_ID[4] ? "can_approve_reject" : "has_to_approve_note";
        let approvalTypeNote = this.intl.t(`fs.common.approval.types.${approvalType}`);

        if(nonCancelled <= 1) {
            approvalTypeNote = this.intl.t("fs.common.approval.following");
        }
        else if(approve.type === undefined || approve.type === '') {
            approvalTypeNote = this.intl.t("fs.common.approval.types.everyone");
        }
        else if(approve.type.id === APPROVAL_ID_BY_TYPE["anyone"]) {
            approvalTypeNote = this.intl.t("fs.common.approval.types.anyone");
        }
        else if(approve.type.id === APPROVAL_ID_BY_TYPE["first_responder"]) {
            approvalTypeNote = this.intl.t("fs.common.approval.types.first_responders");
        }
        return this.intl.t(`fs.common.approval.${approvalNote}`, { approvalType: approvalTypeNote });
    }

    @action
    updateServiceOwners(serviceOwners) {
      this.serviceOwners = serviceOwners;
    }

    @action
    updateApprovalStatus(status) {
        this.store.pushPayload({ [this.modelType]: { id: this.model.id, approvalStatus: status.toString() } });
    }

    @action
    checkAndUpdateApprovalStatus(approvalStatus, triggerableLevel) {
      if (isPresent(approvalStatus) && approvalStatus !== +this.model.approvalStatus) {
        this.updateApprovalStatus(approvalStatus);
      }

      if(isPresent(triggerableLevel)) {
        this.triggerableApprovalLevel = triggerableLevel;
      }
    }

    @action
    editApprovalGroup(dropdown, group) {
      dropdown.actions.close();
      this.approvalGroupToEdit = group;
      this.showCreateGroupModal = true;
    }

    @action
    toggleCreateGroupModal(show) {
      this.approvalGroupToEdit = null;
      this.showCreateGroupModal = show;
    }

    @action
    toggleCreateModal() {
        this.showCreateModal = !this.showCreateModal;
    }

    @action
    toggleCABCreateModal(isCabApproval) {
      this.showCABCreateModal = !this.showCABCreateModal;
      this.isCabApproval = isCabApproval;
    }

    dateTimeFormat(dateTime) {
      let format = this.dateTimeFormats.getFormat['dateTimeAtWithoutSecsAt'];
      format = format.replace(' YYYY', '');
      return TimeUtil.formatDate(dateTime, format, this.moment);
    }

    willDestroy() {
      super.willDestroy(...arguments);
      if (this.hasParallelApprovalsFeature) {
        this.approvalService.resetUpdateHandler();
      }
    }
}