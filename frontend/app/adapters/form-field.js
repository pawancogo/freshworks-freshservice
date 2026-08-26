import ApplicationAdapter from './application';
import { inject as service } from '@ember/service';

export default class FormFieldAdapter extends ApplicationAdapter {
	@service('request-header') requestHeaderService;

	get headers() {
		return this.requestHeaderService.headers;
	}
}
