import Service from '@ember/service';
import { task, timeout } from 'ember-concurrency';
import ENV from 'freshservice/config/environment';

const DEFAULT_POLL_TIME = 1000 * 60 * 5;

export default class SimplePollService extends Service {
	@task(function* (cb, tail_polling_time, head_polling_time){
		while(true) {
			if(head_polling_time) {
				if (ENV.environment === 'test') { return; }
				/* istanbul ignore next */
				yield timeout(typeof head_polling_time === 'function' ? head_polling_time() : head_polling_time);
			}
			try {
				yield cb();
			}
			catch(e) {
				throw new Error(e);
			}
			if(tail_polling_time) {
				if (ENV.environment === 'test') { return; }
				/* istanbul ignore next */
				yield timeout(typeof tail_polling_time === 'function' ? tail_polling_time() : tail_polling_time);
			}
		}
	}) pollTask

	startPolling(cb, tail_polling_time = DEFAULT_POLL_TIME, head_polling_time = DEFAULT_POLL_TIME) {
		return this.pollTask.perform(cb, tail_polling_time, head_polling_time);
	}

	stopPolling(instance) {
		if(!instance || instance.toString() !== '<Task:pollTask.perform()>') {
			throw new Error('Passed instance is not a ember-concurrency task');
		}
		return instance.cancel();
	}

	stopAllPolling() {
		return this.pollTask.cancelAll();
	}
}
