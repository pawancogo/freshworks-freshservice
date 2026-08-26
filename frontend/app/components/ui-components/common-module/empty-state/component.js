import Component from '@glimmer/component';
import { action } from "@ember/object";
import { inject as service } from '@ember/service';

export default class EmptyStateComponent extends Component {
	@service('empty-state') emptyStateService;
	@service flashMessages;
	@service intl;

	@action
	callArgMethod(fun) {
		this.args[fun]?.();
	}

	@action
	async loadSampleData() {
		try {
			const res = await this.emptyStateService.loadSampleData(this.args?.data?.module_key)
			if(res.failed_modules?.length) {
				this.flashMessages.danger(this.intl.t('fs.empty_state.error_msg'));
			} else {
				this.args?.onSampleDataLoaded();
			}
		} catch(err) {
			this.flashMessages.danger(err);
		}
	}
}