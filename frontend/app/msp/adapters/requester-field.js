import ApplicationAdapter from 'freshservice/adapters/application';

export default class RequesterFormFieldAdapter extends ApplicationAdapter {
	urlForFindAll() {
		return `${this.host}/requester_fields`;
	}
}
