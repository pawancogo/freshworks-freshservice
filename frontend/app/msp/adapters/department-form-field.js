import ApplicationAdapter from 'freshservice/adapters/application';

export default class DepartmentFormFieldAdapter extends ApplicationAdapter {
	urlForFindAll() {
		return `${this.host}/department_fields`;
	}
}
