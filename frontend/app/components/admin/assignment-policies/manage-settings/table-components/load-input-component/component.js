import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';

export default class LoadInputComponent extends Component {
	@tracked loadLimit = this.args.row.load_limit || 0;
	@tracked showBtns = false;
	@tracked updatedVal = this.args.row.load_limit || 0;

	@service intl;
	@service fetch;
	@service flashMessages;

	get disableSaveBtn() {
		return this.loadLimit <=0;
	}

	@action
	onLoadInputFocus(e) {
		e.target.select();
	}

	@action
	fieldChange(event) {
		this.loadLimit = +event.target.value;
		this.showBtns = true;
	}

	@action
	preventBlur(event) {
		event.preventDefault();
	}

	@action
	onClear() {
		this.loadLimit = this.updatedVal;
		this.showBtns = false;
	}

	@action
	onFocusIn() {
		this.showBtns = true;
	}

	@action
	onLoadLimit() {
		this.loadLimit = this.args.row.load_limit || 0;
		this.updatedVal = this.args.row.load_limit || 0;
	}

	@action
	updateField() {
		this.showBtns = false;
		this.fetch.request('agents/bulk-update',{
			method: 'PUT',
			body: { ids: [this.args.row.id], workload_configs: [{ module_name: "ticket", load_limit: +this.loadLimit }] }
		}).then(() => {
			this.flashMessages.success(this.intl.t("fs.assignment_policies.manage_settings.load_updated_success"));
			this.updatedVal = this.loadLimit;
		}).catch((err) => {
			const msg = err?.errors?.[0]?.message || this.intl.t('fs.errors.something_went_wrong');
			this.flashMessages.danger(msg);
		});
	}
}
