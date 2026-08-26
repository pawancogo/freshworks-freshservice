import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { INPUT_TYPE_MAP } from 'freshservice/constants/common/custom-field-map';
import htmlSanitize from 'freshservice/utils/html-sanitize';
const ATTACHMENT_FIELD_TYPE = 1014;

export default class ModulePrintEofDetailsComponent extends Component {
	@service currentAccount;

	get eofData() {
		return this.args.model.employeeOffboardingData;
	}

	get formFields() {
		const fields = { smallFields:[], largeFields: []};
		const formData = this.eofData;
		if(formData.field_data.length) {
			formData.field_data.forEach(field => {
				if (field.type !== ATTACHMENT_FIELD_TYPE) {
					if(field.type === INPUT_TYPE_MAP['url']) {
						field.value = htmlSanitize(field.value, { noTags: true});
					}
					if(((typeof field.value) === 'string') && field.value.length > 100) {
						fields.largeFields.push(field);
					} else {
						fields.smallFields.push(field);
					}
				}
			});
		}
		return fields;
	}
}
