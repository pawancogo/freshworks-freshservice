import InteractivityBeaconComponent from 'ember-analytics-collector/components/interactivity-beacon/component';
import { run } from '@ember/runloop';
import { action } from '@ember/object';
import classic from 'ember-classic-decorator';

import { APP_READY_EVENT } from 'freshservice/constants/app-constants';

const EMBER_APP_READY_TIMEOUT = 500; // ms

@classic
export default class InteractivityBeaconComponentExtended extends InteractivityBeaconComponent {
	/**
	 * Additional role for the component :
	 * 	- Publishes frontend-app-loaded event to legacy, that will be used to load deferred assets
	 */
	publishReadyEvent() {
		/* eslint-disable no-console */
		console.log(`LOG: ['${APP_READY_EVENT}'] :: Event posted from Ember >>`);

		window.dispatchEvent(new Event(APP_READY_EVENT));
	}

	@action
	onInsert() {
		run.later(this.publishReadyEvent, EMBER_APP_READY_TIMEOUT);
	}
}
