import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import { workspaceUrlPrefix } from 'freshservice/utils/workspace';
import { FORM_FIELD_API } from 'freshservice/constants/admin/itom/oncall-schedules';

export default class OnCallScheduleComponent extends Component {

	linkToFormFields = null;
	scheduleId = this.args.model.id;
	calenderLink = `/itil/calendar?type=oncall&group=${this.args.model.agentGroupId}`;
	scheduleName;

	@service flashMessages;
	@service intl;
	@service currentAccount;
	@service router;
	@service agentsGroups;
	@service('oncall-schedule') scheduleService;

	@tracked deleteModalActive = false;
	@tracked editScheduleModalActive = false;
	@tracked activeTabIndex;

	@tracked schedule;

	get isIncidentTTDisabled() {
		return !this.currentAccount.isCurrentWsIncidentEnabled();
	}

    get breadcrumbs() {
		return [
			{
				title: this.intl.t("fs.oncall_schedule.title"),
				testId: 'oncall-schedule-title',
				linkToPjax: {
				  transitionTo: {
					name: "admin.itom.oncall-schedules.index"
				  }
				}
			}, 
			{
				title: this.scheduleName,
				testId: 'oncall-schedule-name'
			}
		]
	}

	/**
	 * Get the shift length in schedule
	 */
	get shiftsLength() {
    return this.schedule.shifts.length;
  }

	/**
	 * Fetch schedule. This is called to reload the schedule if shift is deleted
	 */
	@(task(function* () {
		this.schedule = null;
		const newScheduleModel = yield this.scheduleService.fetchSchedule.perform(this.scheduleId);
		this.schedule = newScheduleModel;
	}).drop()) getSchedule;

	constructor() {
		super(...arguments);
		this.schedule = this.args.model;
		this.scheduleName = this.schedule.name;
		this.linkToFormFields = FORM_FIELD_API.replace('{workspacePath}', workspaceUrlPrefix());
		const activeTabName = this.router.currentRoute.metadata?.activeTab;
		this.activeTabIndex = activeTabName === 'escalation-policies' ? 1 : 0;
	}

	@action
	showDeleteModal() {
		this.deleteModalActive = true;
	}

	/**
	 * Delete schedule
	 */
	@action
	deleteSchedule() {
		this.schedule.destroyRecord().then(() => {
			this.agentsGroups.fetchAgentsGroupsTask.perform();
			this.router.transitionTo('admin.itom.oncall-schedules.index');
			this.flashMessages.success(this.intl.t('fs.oncall_schedule.schedule.schedule_delete_success'));
		}).catch(() => {
			this.deleteModalActive = false;
			this.flashMessages.danger(this.intl.t('fs.oncall_schedule.schedule.schedule_delete_failure'));
		})
	}

	@action
	closeEditScheduleModal() {
		this.editScheduleModalActive = false;
	}

}
