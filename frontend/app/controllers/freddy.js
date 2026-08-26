import Controller from '@ember/controller';
import { MFEController } from 'freshservice/constants/mfe-controller';
import { jsonStringify } from 'freshservice/utils/common';
import ENV from 'freshservice/config/environment';

export default class FreddyController extends Controller {

	constructor() {
		super(...arguments);
		MFEController.namespace('mfe1').subscribe('from_child_react', (msg) => {
			/* eslint-disable no-console */
			(ENV.environment === 'development') && console.log(`Message received from MFE <pre>${jsonStringify(msg, null, 2)}</pre>`,true);
		});
	}

}
