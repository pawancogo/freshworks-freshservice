import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action, set } from '@ember/object';
import { inject as service } from '@ember/service';

export default class WsComponent extends Component {
	workSchedules = this.args.options.config?.workSchedules;

	get selectedWorkSchedule() {
		return this.workSchedules?.find(ws => ws.id === this.args.row.work_schedule_id) || {};
	}

	@tracked model = { workSchedule: this.selectedWorkSchedule.id };

	@service intl;
	@service fetch;
	@service flashMessages;

	@action
	updateField(object, fieldName, value) {
		set(object, fieldName, value);
		this.fetch.request('agents/bulk-update', {
			method: 'PUT',
			body: { ids:[this.args.row.id], work_schedule_id: value }
		}).then(() => {
			this.flashMessages.success(this.intl.t("fs.assignment_policies.manage_settings.ws_updated_success"));
		}).catch((err) => {
			const msg = err?.errors?.[0]?.message || this.intl.t('fs.errors.something_went_wrong');
			this.flashMessages.danger(msg);
		});
	}

	@action
	onRowChange() {
		this.model = { workSchedule: this.selectedWorkSchedule.id };
	}
}
