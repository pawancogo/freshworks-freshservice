import Component from '@glimmer/component';
import { reads } from 'macro-decorators';
import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import SCHEDULE_CONSTANTS from 'freshservice/constants/admin/itom/oncall-schedules';

export default class OncallScheduleShiftComponent extends Component {
	linkToSetupOncall = SCHEDULE_CONSTANTS.SUPPORT_ARTICLE_LINKS.SETUP_ONCALL;

	@reads('args.model.schedule.id') scheduleId;
	@reads('args.model') shiftModel;
	@reads('args.editAction') editAction;

	@service intl;
	@service currentAccount;
	@service router;
	@service flashMessages;
	@service store;

	@tracked rosterDetailsTabComponent;
	@tracked shiftRemindersTabComponent;
	@tracked cancelModalActive = false;

	get breadcrumbs() {
		let items = [];
		items.push({
			title: this.intl.t('fs.oncall_schedule.title'),
			testId: 'on-call-schedule-title',
			linkToPjax: {
				transitionTo: {
					name: 'admin.itom.oncall-schedules.index',
				},
			},
		});
		if (
			this.shiftModel?.get('schedule.name') &&
			this.shiftModel.get('schedule.id')
		) {
			items.push({
				title: this.shiftModel.get('schedule.name'),
				testId: 'ocs-shift-list-page',
				linkToPjax: {
					transitionTo: {
						name: 'admin.itom.oncall-schedules.show',
						models: this.shiftModel.get('schedule.id'),
					},
				},
			});
		}
		if (this.editAction && this.shiftModel?.name) {
			items.push({
				title: this.shiftModel.name,
				testId: 'edit-shift',
			});
		} else {
			items.push({
				title: this.intl.t('fs.oncall_schedule.shift.create_a_shift'),
				testId: 'new-shift-create',
			});
		}
		return items;
	}

	/**
	 * Rollback Shift, Roster and Member models
	 */
	rollbackShift() {
		this.shiftModel.rosters.forEach((roster) => {
			roster?.members.forEach((member) => member?.rollbackAttributes());
			roster?.rollbackAttributes();
		});
		this.shiftModel.rollbackAttributes();
	}

	@action
	async saveAction() {
		try {
			if (this.rosterDetailsTabComponent) {
				const result = await this.rosterDetailsTabComponent.saveAction(
					this.shiftModel
				);

				// Check if validation failed
				if ((result && result.success === false && result.isValidationError) || !result) {
					// Validation failed - don't save shift reminders
					return;
				}
			}

			if (this.shiftRemindersTabComponent) {
				await this.shiftRemindersTabComponent.saveAction();
			}
		} catch (error) {
				console.info('Save operation failed');
		}
	}

	/**
	 * Delete shift and route to shift list page
	 */
	@action
	deleteShift() {
		//After delete of shift, this.scheduleId will not exist. Hence, saving it before shift destroy
		const scheduleId = this.scheduleId;
		this.shiftModel
			.destroyRecord({
				adapterOptions: {
					schedule_id: this.scheduleId,
					mode: 'delete',
				},
			})
			.then(() => {
				this.router.transitionTo(
					'admin.itom.oncall-schedules.show',
					scheduleId
				);
				this.flashMessages.success(
					this.intl.t('fs.oncall_schedule.shift.success_shift_delete')
				);
			})
			.catch(() => {
				this.deleteModalActive = false;
				this.flashMessages.danger(
					this.intl.t('fs.oncall_schedule.shift.shift_delete_failure')
				);
			});
	}

	/**
	 * Action for cancel button. Rollback the attributes and route to shift list page
	 */
	@action
	cancelShift() {
		//After rollback scheduleId will be undefined, hence storing it before rolling back the model
		const id = this.scheduleId;
		this.rollbackShift();
		this.router.transitionTo('admin.itom.oncall-schedules.show', id);
	}

	@action
	setRosterDetailsTabRef(component) {
		this.rosterDetailsTabComponent = component;
	}

	@action
	setShiftRemindersTabRef(component) {
		this.shiftRemindersTabComponent = component;
	}

	willDestroy() {
		super.willDestroy(...arguments);
		this.rollbackShift();
		this.store.peekAll('roster').forEach((roster) => {
			if (roster.isNew) {
				this.store.unloadRecord(roster);
			}
		});
	}
}
