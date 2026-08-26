import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
export default class AmsServicesDetailsRelationshipsComponent extends Component {
	@service fetch;
	@service currentAccount;
	@service('oncall-schedule') oncallScheduleService;

	@tracked relationshipData = null;

    get relationshipMapFullViewUrl() {
        return `/a/services/${this.args.model?.id}/relationship-map`;
    }

	@task(function* () {
		// TODO: Will convert this to memberAction later if asset model is required.
		this.relationshipData = yield this.fetch.request(`services/${this.args.model?.id}/relationships?level=1`).catch(() => {
						return {}
				});
	}) initTask;

	@action
	didInsert() {
		this.initTask.perform();
	}
}
