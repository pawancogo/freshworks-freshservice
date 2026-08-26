import Service from '@ember/service';
import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { task } from 'ember-concurrency';

export default class FreddyConfigsDataService extends Service {
	@service fetch;
	@tracked apiData = {};

	setApiData(data = {}) {
		this.apiData = data;
	}

	getAPIdata() {
		this.fetchFreddyConfigs.perform();
	}

	@(task(function* () {
		try {
			const response = yield this.fetch.request('freddy-configs', { method: 'GET' });
			this.apiData = response?.configs || {};
		} catch (_error) {
			this.apiData = {};
		}
	}).drop())
	fetchFreddyConfigs;
}
