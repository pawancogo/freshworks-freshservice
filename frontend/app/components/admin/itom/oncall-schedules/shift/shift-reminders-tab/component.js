import Component from '@glimmer/component';
import { action, set } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { reads } from 'macro-decorators';
import { task } from 'ember-concurrency';
import EmberObject from '@ember/object';
import {
	SHIFT_REMINDER_INTERVAL_IN_MINS,
	CHANNEL_ID_MAP,
} from 'freshservice/constants/admin/itom/shift';

export default class ShiftRemindersComponent extends Component {
	@reads('args.editAction') editAction;

	@service flashMessages;
	@service intl;
	@service currentAccount;

	@tracked shiftReminderObject = EmberObject.create({
		channels: [CHANNEL_ID_MAP.EMAIL],
		reminder_time_in_minutes: SHIFT_REMINDER_INTERVAL_IN_MINS,
		is_admin_overridden: true,
		enabled: true,
	});
	@tracked isAdminOverriddenState = true;

	get shiftModel() {
		return this.args.shiftModel;
	}

	get isTimeIntervalDisabled() {
		return (
			!this.isAdminOverriddenState ||
			!this.shiftReminderObject.enabled
		);
	}

	get tooltipMsg() {
		if(this.isAdminOverriddenState) {
			return this.intl.t('fs.oncall_schedule.shift.shift_reminders.override_agent_tooltip');
		}
		return this.intl.t('fs.oncall_schedule.shift.shift_reminders.disabled_tooltip');
	}

	@(task(function* () {
		try {
			let response;

			if (this.shiftModel && this.shiftModel.id) {
				response = yield this.shiftModel.getShiftReminderPreferences();
			} else if (this.shiftModel && this.shiftModel.schedule) {
				response = yield this.shiftModel.getDefaultReminderPreferences();
			}
			const apiData = {
				channels: response.channels,
				reminder_time_in_minutes:
					response.reminder_time_in_minutes ?? SHIFT_REMINDER_INTERVAL_IN_MINS,
				is_admin_overridden: response.is_admin_overridden ?? false,
				enabled: response.enabled ?? true,
			};
			if (response.id) {
				apiData.id = response.id;
			}
			set(this, 'shiftReminderObject', apiData);
			this.isAdminOverriddenState = apiData.is_admin_overridden;
		} catch (error) {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}).drop())
	initTask;

	constructor() {
		super(...arguments);

		this.initTask.perform();

		// Register this component with the parent
		if (this.args.onRegister) {
			this.args.onRegister(this);
		}
	}

	buildReminderData() {
		const data = {
			channels: this.shiftReminderObject.channels,
			reminder_time_in_minutes: this.shiftReminderObject.reminder_time_in_minutes,
			is_admin_overridden: this.shiftReminderObject.is_admin_overridden,
		};

		if (this.editAction && this.shiftReminderObject.id) {
			data.id = this.shiftReminderObject.id;
		}

		return data;
	}

	handleSaveError() {
		this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
	}

	@action
	onOverrideAgentSettingsChange(event) {
		const isChecked = event.target.checked;
		set(this.shiftReminderObject, 'is_admin_overridden', isChecked);
		this.isAdminOverriddenState = isChecked;
	}

	@action
	saveAction() {
		const reminderData = this.buildReminderData();
		const apiMethod = this.editAction
			? 'updateShiftReminderPreferences'
			: 'createShiftReminderPreferences';

		if(this.editAction && !this.shiftReminderObject.enabled) {
			return;
		}
		return this.shiftModel[apiMethod](reminderData).catch(() =>
			this.handleSaveError()
		);
	}
}
