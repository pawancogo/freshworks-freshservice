import Component from '@glimmer/component';
import { camelize } from '@ember/string';
import unEscapeSpecialChars from 'freshservice/utils/unescape-special-chars';
import htmlSanitize from 'freshservice/utils/html-sanitize';

const ATTACHMENT_FIELD_TYPE = 1014;
const LOOKUP_FIELD_TYPES = [501, 502];
const CUSTOM_URL_FIELD_TYPE = 1009;

export default class AppComponentsDescriptionEobComponent extends Component {
	get fieldsData() {
		let eobData = this.args.eobData;
		eobData.forEach((field) => {
			if (field.type === ATTACHMENT_FIELD_TYPE) {
				field['attachments'] = field.value.map((attachment) => this.camelizeKeys(attachment));
			} else if (field.type == CUSTOM_URL_FIELD_TYPE) {
				field.value = htmlSanitize(field.value, {noTags: true})
			} else if (!LOOKUP_FIELD_TYPES.includes(field.type)) {
				if(typeof field.value === 'string') {
					field.value = unEscapeSpecialChars(field.value);
				} else if(Array.isArray(field.value)) {
					field.value = field.value.map((value) => unEscapeSpecialChars(value));
				}
			}
		});
		return eobData;
	}

	get custom_url_type(){
		return CUSTOM_URL_FIELD_TYPE;
	}

	camelizeKeys(object) {
		return Object.keys(object).reduce((acc, key) => {
			acc[camelize(key)] = object[key];
			return acc;
		}, {});
	}
}
