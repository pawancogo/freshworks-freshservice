import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { task } from 'ember-concurrency';
import { inject as service } from '@ember/service';
import { reads } from 'macro-decorators';
import { jsonStringify } from 'freshservice/utils/common';
import { URLS } from 'freshservice/constants/ams/common';

export default class ModuleAmsListLightTableComponentsPayloadCellComponent extends Component {
	@service fetch;
	@service store;
	@service intl;

	@reads('args.row.content') log;

	@tracked isPayloadModalOpen = false;

	@task(function* () {
		const url = this.intl.formatMessage(URLS.ALERT_LOG_PAYLOAD, {
			alertId: this.log.alertId,
			logId: this.log.uuid
		});
		const response = yield this.fetch.request(url);
		this.store.pushPayload('alert-log', {
			alert_logs: [{
				id: this.log.id,
				payload: response.payload,
			}]
		});
	}) fetchPayload;

	@action
	onViewPayload() {
		if (Object.keys(this.log.payload || {}).length === 0) {
			this.fetchPayload.perform();
		}
		this.isPayloadModalOpen = true;
	}

	@action
	onClosePayload() {
		this.isPayloadModalOpen = false;
	}

	get payload() {
		return jsonStringify(this.log.payload, null, 2);
	}

	get clipboardText() {
		return jsonStringify(this.log.payload);
	}
}
