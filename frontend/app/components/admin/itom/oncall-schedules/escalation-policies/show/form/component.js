import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { task } from 'ember-concurrency';
import { inject as service } from '@ember/service';
import { reads } from 'macro-decorators';

import {
	EP_FORM,
	NOTIFICATION_CHANNELS,
	EP_ALL_SHIFTS_ID,
} from 'freshservice/constants/admin/itom/escalation-policy-form';

import { getAllShiftsModel } from 'freshservice/utils/modules/oncall-schedule/common';

export default class AdminItomOCSEscalationPoliciesShowFormComponent extends Component {

	allShiftsId = EP_ALL_SHIFTS_ID;

	@service intl;
	@service store;
	@service router;
	@service flashMessages;
	@service currentAccount;
	@service currentUser;

	@reads('args.model') model;
	@tracked formSchema;
	@tracked isInvalidPhWarningModalActive = false;

	get isSlackEnabled() {
		return !!this.currentAccount.installedApps.service_bot_slack;
	}

	get isMSTeamsAuthorized() {
		return this.currentAccount.isFreshidV2Account && !!this.currentAccount.installedApps?.msteams && this.currentAccount.installedApps.msteams?.version >= 'V2';
	}

	get hasFeatureMSTeamsV2() {
		return this.currentAccount.hasTempFeature('ms_teams_v2');
	}

	get shifts() {
		return this.model.schedule.get('shifts');
	}

	get hasNoManageAbility() {
		return !this.currentUser.hasAbility('manage_schedules');
	}

	@(task(function* (model, skipInvalidPhConfirmModal = false) {
		const { validations } = yield this.model.validate();
		if (validations.isValid && this.model.hasDirtyAttributes) {
			if (!skipInvalidPhConfirmModal && this.model.invalidPhUsers.length) {
				this.isInvalidPhWarningModalActive = true;
				return;
			}
			const isNew = this.model.isNew;
			this.model
				.save({
					adapterOptions: {
						scheduleId: this.model.schedule.get('id'),
					},
				})
				.then(() => {
					isNew
						? this.flashMessages.success(this.intl.t('fs.oncall_schedule.ep.show.submit.create_success'))
						: this.flashMessages.success(this.intl.t('fs.oncall_schedule.ep.show.submit.update_success'));
					this.onClose();
				})
				.catch(() => {
					isNew
						? this.flashMessages.danger(this.intl.t('fs.oncall_schedule.ep.show.submit.create_failure'))
						: this.flashMessages.danger(this.intl.t('fs.oncall_schedule.ep.show.submit.update_failure'));
				});
		}
	}).drop()) saveModel;

	constructor() {
		super(...arguments);
		this.formSchema = this.buildSchema();
	}

	buildSchema() {
		const notificationChannels = NOTIFICATION_CHANNELS.fieldChoices.filter((channel) => {
			if (channel.text === 'Slack') {
				return this.isSlackEnabled;
			} else if (channel.text === 'MS Teams') {
				return this.hasFeatureMSTeamsV2 && this.isMSTeamsAuthorized;
			}
			return true;
		});
		const schema = EP_FORM(this.intl);
		schema.fields.forEach((field) => {
			if (field.name === 'shiftIds') {
				field.getChoices = [
					getAllShiftsModel.call(this),
					...this.shifts.toArray(),
				].map(({ id, name }) => ({ id, name }));
			} else if (
				field.name === 'escalation_policy_path' ||
				field.name === 'stakeholders'
			) {
				field.fieldOptions.notificationChannels = notificationChannels;
			}
			field.editable = !this.hasNoManageAbility;
		});
		return schema;
	}

	@action
	onClose() {
		this.router.transitionTo('admin.itom.oncall-schedules.show', this.model.schedule.get('id'));
	}

	@action
	saveModelWithInvalidPh() {
		this.saveModel.perform(this.model, true);
		this.isInvalidPhWarningModalActive = false;
	}

	@action
	cancelSaveModelWithInvalidPh() {
		this.isInvalidPhWarningModalActive = false;
	}

	@action
	onUpdateModel(model, fieldName, value) {
		if (fieldName === 'shiftIds' && value?.includes?.(this.allShiftsId)) {
			if (model.shiftIds.length && model.shiftIds[0] === this.allShiftsId) {
				model.shiftIds = value.filter((shiftId) => shiftId !== this.allShiftsId);
			} else {
				model.shiftIds = [this.allShiftsId];
			}
		} else {
			model[fieldName] = value;
		}
	}
}
