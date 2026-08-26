import Component from '@glimmer/component';

import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import { mapBy } from 'macro-decorators';

// constants
import MODULE_CONFIG from 'freshservice/constants/tasks/module-config';

export default class ModuleTasksListBulkActionsMarkAsCompleteComponent extends Component {
	@service intl;
	@service flashMessages;
	@service fetch;
	
	markAsCompletedStatus = 3

	@mapBy('args.selectedRows', 'id') displayIds;

	@(task(function* () {
		let payload = { ids: this.displayIds.map(Number), status: this.markAsCompletedStatus };

		yield this.fetch
			.request(MODULE_CONFIG.urls.markAsComplete, { method: 'PUT', body: payload })
			.then(response => this.args.onBulkActionSuccessCallback(response, this.args.selectedRows, 'markComplete'))
			.catch(() => {
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
				this.args.resetSelectionCallback?.();
			});
	}).drop())
	completeAction;
}