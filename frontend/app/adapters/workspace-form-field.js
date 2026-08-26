import FormFieldAdapter from './form-field';

export default class WorkspaceFormFieldAdapter extends FormFieldAdapter {
	urlForFindAll() {
		return `${this.host}/workspace_form_fields`;
	}
}
