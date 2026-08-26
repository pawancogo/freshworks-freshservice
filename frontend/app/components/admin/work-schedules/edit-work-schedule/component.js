import Component from '@glimmer/component';
import InfinityModel from 'ember-infinity/lib/infinity-model';
import translatePaths from 'freshservice/utils/translate-path-value';

import { A } from '@ember/array';
import { later } from '@ember/runloop';
import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { action, set, setProperties } from '@ember/object';
import { groupOptionsByWorkspace } from 'freshservice/utils/workspace';
import { WORK_SCHEDULE_DESCRIPTION } from 'freshservice/constants/work-schedule';

const PAGE_SIZE = 30;

const ExtendedAgentInfinityModel = InfinityModel.extend({
  afterInfinityModel(response) {
    return this._super(response);
  }
});

const ExtendedPMRequestersInfinityModel = InfinityModel.extend({
  afterInfinityModel(response) {
    return this._super(response);
  }
});

export default class AdminWorkSchedulesEditWorkScheduleComponent extends Component {

  @service intl;
  @service store;
  @service router;
  @service infinity;
  @service flashMessages;
  @service currentAccount;
  @service('work-schedule') workScheduleService;

  @tracked agentsCount = 0;
  @tracked pmRequestersCount = 0;
  @tracked currentSelectedTab = 'agents';
  @tracked businessHoursList;
  @tracked agentsInfinityModel = A([]);
  @tracked pmRequesterInfinityModel = A([]);
  @tracked validationFailures = [];
  @tracked showPopup = false;
  @tracked showInfinityLoader = false
  @tracked showAssignMembersBanner = false;

  WORK_SCHEDULE_DESCRIPTION = WORK_SCHEDULE_DESCRIPTION(this.currentAccount).filter(item => item.showSection);

  get breadcrumbs() {
	return [
		{
			title: this.intl.t("fs.workload.work_schedule.title"),
			testId: 'work-schedule-title',
			linkTo: {
				route: "admin.work-schedules",
				models: []
			}
		},
		{
			title: this.args.type === "createWorkSchedule" ? this.intl.t("fs.workload.work_schedule.create_work_schedule") : this.intl.t("fs.workload.work_schedule.edit_work_schedule")
		}
	];
  }

  get currentKey() {
    return this.currentSelectedTab === 'agents' ? 'agents' : 'users';
  }

  get workScheduleMembers() {
    return this.currentSelectedTab === 'agents' ? this.agentsInfinityModel : this.pmRequesterInfinityModel;
  }

  get shouldHideLoader() {
    if (this.args.type === 'createWorkSchedule') {
      return true;
    }
    return this.currentSelectedTab === 'agents' ? this.agentsInfinityModel.reachedInfinity : this.pmRequesterInfinityModel.reachedInfinity;
  }

  get fetchMembersParams() {
    return {
      id: this.workScheduleService.getWorkScheduleId(),
      perPage: PAGE_SIZE,
      store: this.workScheduleService,
      storeFindMethod: 'fetchWorkScheduleMembers'
    }
  }

  constructor() {
    super(...arguments);
    this.fetchBusinessHours.perform();
    this.fetchMembers.perform();
    this.fetchPMRequesters.perform();
    translatePaths(this.WORK_SCHEDULE_DESCRIPTION, this.intl);
  }

  /**
   * Returns an array with member Ids
   * @param {*} modelSchema -> Work schedule model
   * @return {[]}
  */
  _getAddedMembers(modelSchema) {
    return modelSchema.get(this.currentKey).map(member => member.id)
  }

  /**
   * Fetches all workspaces if esm enabled
  */
  async fetchWorkspaces() {
    let workspaceList = this.store.peekAll('workspace');
    if (!workspaceList.length) {
      await this.store.findAll('workspace');
    }
  }

  /**
   * Shows empty members banner and scrolls to this section when the user tries to save.
   * @param {Boolean} hasMembersAdded
  */
  shouldShowMembersBannner(hasMembersAdded) {
    if (!hasMembersAdded) {
      this.showAssignMembersBanner = true;

      // Auto scroll to error banner
      later(() => {
        let errorBanner = document.querySelector('.work-schedule-empty-members');
        errorBanner && errorBanner.scrollIntoView({ behavior: 'smooth', block: 'center', inline: 'nearest' });
      }, 100);
    }
    else {
      this.showAssignMembersBanner = false;
    }
  }

  /**
   * constructs business hours payload to workspaces format
  */
  _constructWorkspaceBusinessHoursPayload() {
    this.businessHoursList.forEach(businessHour => {
      set(businessHour, 'workspace', this.store.peekRecord('workspace', businessHour.get('workspaceId')));
      businessHour.groupName = businessHour.name;
    });
    this.businessHoursList = groupOptionsByWorkspace(this.businessHoursList);
  }

  // task to fetch members
  @task(function* () {
    if (this.workScheduleService.getWorkScheduleId()) {
      try {
        this.agentsInfinityModel = yield this.infinity.model('agent', { ...this.fetchMembersParams, type: 'agents' }, ExtendedAgentInfinityModel);
        this.showInfinityLoader = true;
        this.agentsCount = this.agentsInfinityModel.meta.total;
        return this.agentsInfinityModel;
      } catch {
        let errorMsg = this.intl.t('fs.errors.something_went_wrong');
        this.flashMessages.danger(errorMsg);
      }
    }
    else {
      this.agentsInfinityModel.reachedInfinity = true;
    }

  }).restartable() fetchMembers;

  @task(function* () {
    this.businessHoursList = this.store.peekAll('business-hour');
    if (!this.businessHoursList.length) {
      this.businessHoursList = yield this.store.query('business-hour', { scope: 'account' });
    }
    if (this.currentAccount.isMultiWorkspaceMode) {
      yield this.fetchWorkspaces.perform();
      this._constructWorkspaceBusinessHoursPayload();
    }
  }).restartable() fetchBusinessHours;

  @task(function* () {
    let workspaceList = this.store.peekAll('workspace');
    if (!workspaceList.length) {
      yield this.store.findAll('workspace');
    }
  }).restartable() fetchWorkspaces;

  // task to fetch pm requesters
  @task(function* () {
    if (this.workScheduleService.getWorkScheduleId()) {
      try {
        this.pmRequesterInfinityModel = yield this.infinity.model('pm_requesters', { ...this.fetchMembersParams, type: 'pm_requesters' }, ExtendedPMRequestersInfinityModel);
        this.pmRequestersCount = this.pmRequesterInfinityModel.meta.total;
        return this.pmRequesterInfinityModel;
      } catch {
        let errorMsg = this.intl.t('fs.errors.something_went_wrong');
        this.flashMessages.danger(errorMsg);
      }
    }
    else {
      this.pmRequesterInfinityModel.reachedInfinity = true;
    }
  }).restartable() fetchPMRequesters;

  @action
  updateWorkScheduleForm(model, key, value) {
    set(model, key, value);
  }

  @action
  saveWorkSchedule() {
    let hasMembersAdded = this.agentsCount || this.pmRequestersCount;
    this.shouldShowMembersBannner(hasMembersAdded);
    hasMembersAdded && this.args.modelSchema.validate().then(({ validations }) => {
      if (validations.isValid) {
        this.validationFailures = validations.errors;
        this.args.modelSchema.save().then(() => {
          this.args.type === 'createWorkSchedule' ? this.flashMessages.success(this.intl.t('fs.workload.work_schedule.create_success')) : this.flashMessages.success(this.intl.t('fs.workload.work_schedule.update_success'));
          this.router.transitionTo('admin.work-schedules');
        }, (err) => {
          if ('errors' in err) {
            let error = err['errors'][0];
            this.flashMessages.danger(`${error.field.fs_capitalize()} - ${error.message}`);
          }
          else {
            this.flashMessages.danger(this.intl.t('fs.common.try_again_message'));
          }
        });
      }
      else {
        this.validationFailures = validations.errors
      }
    });
  }

  @action
  addMembers() {
    let existingMembers = this.args.modelSchema.get('members') || {};
    if ('added' in existingMembers) {
      existingMembers.added.push(...this._getAddedMembers(this.args.modelSchema));
    }
    else {
      existingMembers.added = this._getAddedMembers(this.args.modelSchema);
    }
    this.handleAdditions(this.args.modelSchema, existingMembers);
    set(this.args.modelSchema, 'members', existingMembers);
    set(this.args.modelSchema, 'members', { ...this.args.modelSchema.members });
  }

  @action
  handleAdditions(modelSchema, existingMembers) {
    this.currentSelectedTab === 'agents' ? this.agentsCount += this.args.modelSchema.get(this.currentKey).length : this.pmRequestersCount += this.args.modelSchema.get(this.currentKey).length;
    this.currentSelectedTab === 'agents' ? this.agentsInfinityModel.pushObjects(this.args.modelSchema.get('agents')) : this.pmRequesterInfinityModel.pushObjects(this.args.modelSchema.get('users'));
    let addedMembers = this._getAddedMembers(this.args.modelSchema);
    if ('removed' in existingMembers) {
      existingMembers.removed = A(existingMembers.removed);
      addedMembers.forEach(member => {
        existingMembers.removed = existingMembers.removed.without(+member);
      })
    }
    set(this.args.modelSchema, this.currentKey, null);
  }

  @action
  removeMembers(modelSchema, member) {
    let existingMembers = this.args.modelSchema.get('members') || {};
    if ('removed' in existingMembers) {
      existingMembers.removed.push(member.id);
    }
    else {
      existingMembers.removed = [member.id];
    }
    this.handleRemovals(member, existingMembers);
    set(this.args.modelSchema, 'members', existingMembers);
    set(this.args.modelSchema, 'members', { ...this.args.modelSchema.members });

  }

  @action
  handleRemovals(member, existingMembers) {
    this.currentSelectedTab === 'agents' ? this.agentsCount -= 1 : this.pmRequestersCount -= 1;
    this.currentSelectedTab === 'agents' ? this.agentsInfinityModel.removeObject(this.agentsInfinityModel.findBy('id', member.id)) : this.pmRequesterInfinityModel.removeObject(this.pmRequesterInfinityModel.findBy('id', member.id));
    if ('added' in existingMembers) {
      existingMembers.added = A(existingMembers.added).without(member.id);
    }
  }

  @action
  onInfinityLoadMembers(model) {
    this.infinity.infinityLoad(model);
  }

  @action
  updateCurrentTab(modelSchema, value) {
    this.currentSelectedTab = value;
    setProperties(this.args.modelSchema, {
      users: null,
      agents: null
    });
  }

  @action
  deleteWorkSchedule() {
    this.args.modelSchema.destroyRecord().then(() => {
      this.flashMessages.success(this.intl.t('fs.workload.work_schedule.delete_success'));
      this.router.transitionTo('admin.work-schedules')
    }, () => {
      this.flashMessages.success(this.intl.t('fs.common.try_again_message'));
    })
  }

  @action
  cancelSchedule() {
    if (this.args.type === 'createWorkSchedule') {
      this.showPopup = false;
      this.args.modelSchema.destroyRecord();
      this.router.transitionTo('admin.work-schedules')
    }
    else if (!this.args.modelSchema.businessCalendarId) {
      this.showPopup = true;
    }
    else {
      this.router.transitionTo('admin.work-schedules');
    }
  }

}
