import Component from '@glimmer/component';
import { INPUT_TYPE_MAP } from 'freshservice/constants/common/custom-field-map';
import htmlSanitize from 'freshservice/utils/html-sanitize';

const ATTACHMENT_FIELD_TYPE = 1014;

export default class ModulePrintEobDetailsComponent extends Component {

	get formFields() {
		const fields = { smallFields:[], largeFields: []};
		const formData = this.args.model.employeeOnboardingData;
		formData.forEach(field => {
			if (field.type === ATTACHMENT_FIELD_TYPE) {
				if(field.value.length) {
					field.value = field.value.map(attachment => attachment.name).join(', ');
				} else {
					field.value = '';
				}
			}
			if(field.type === INPUT_TYPE_MAP['url']) {
				field.value = htmlSanitize(field.value, { noTags: true});
			}
			if(((typeof field.value) === 'string') && field.value.length > 100) {
				fields.largeFields.push(field);
			} else {
				fields.smallFields.push(field);
			}
		});
		return fields;
	}

}
