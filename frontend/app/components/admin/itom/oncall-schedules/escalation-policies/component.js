import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { A } from '@ember/array';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { task } from 'ember-concurrency';
import { reads } from 'macro-decorators';
import { EP_STATUS, ESCALATION_POLICY_COUNT } from 'freshservice/constants/admin/itom/escalation-policy';

export default class AdminItomOCSEscalationPoliciesComponent extends Component {

  @service intl;
  @service store;
  @service flashMessages;
  @service currentAccount;
  @service('oncall-schedule') oncallScheduleService;

  @reads('args.schedule') schedule;

  @tracked policies = [];
  @tracked isDeleteConfirmationOpen = false;
  @tracked policyToDelete;

  maxPolicyLimit = ESCALATION_POLICY_COUNT.MAX;
  minPolicyLimit = ESCALATION_POLICY_COUNT.MIN;
  epActive = EP_STATUS.ACTIVE;

	constructor() {
		super(...arguments);
		this.fetchEscalationPoliciesList.perform();
	}

  @task(function* () {
    yield this.store.query('escalation-policy', {
      scheduleId: this.schedule.id
    }).then((data) => {
      this.policies = data;
    }).catch(() => {
      this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
    });
  }) fetchEscalationPoliciesList;

  updateElementPosition(event, element, classProperty) {
    let target = element.querySelector(classProperty);
    let { x, y } = element.getBoundingClientRect();

    if (event?.dataTransfer?.setDragImage) {
      event.dataTransfer.setDragImage(target, event.clientX - x, event.clientY - y);
    }
  }

  reorder(updatedList) {
    let reorderedList = {};

    updatedList.forEach((rule, index) => {
      reorderedList[rule.id] = index + 1;
    });

    this.oncallScheduleService.reorderedListScheduleId = this.schedule.id;
    this.policies.firstObject.reorder({reorder_list: reorderedList});

    this.policies = updatedList;
  }

  @action
  openDeleteConfirmation(policy) {
    this.policyToDelete = policy;
    this.isDeleteConfirmationOpen = true;
  }

  @action
  updateStatus(policy) {
    policy.status = policy.status === EP_STATUS.ACTIVE ? EP_STATUS.INACTIVE : EP_STATUS.ACTIVE;
    policy.save({
      adapterOptions: {
        scheduleId: this.schedule.id
      }
    });
  }

  @action
  policyItemDragStart({ event, element }) {
    if (event && element) {
      this.updateElementPosition(event, element, '.ep-list');
    }
  }

  @action
  policyItemDragEnd({ sourceList, sourceIndex, targetList, targetIndex }) {
    sourceList = sourceList.toArray();
    targetList = targetList.toArray();

    sourceList = A(sourceList);
    targetList = A(targetList);

    if (sourceList === targetList && sourceIndex === targetIndex) {
      return;
    }

    const item = sourceList.objectAt(sourceIndex);
    targetList.removeAt(sourceIndex)
    targetList.insertAt(targetIndex, item);
    this.reorder(targetList);
  }

  @action
  onDeleteConfirmClose() {
    this.isDeleteConfirmationOpen = false;
  }

  @action
  getShifts(policy) {
    return policy.shiftIds.length ?
			policy.shiftIds.map(shiftId => '<span class="shifts">' + this.store.peekRecord('shift', shiftId)?.name + '</span>').join(',') : '-';
  }
}
