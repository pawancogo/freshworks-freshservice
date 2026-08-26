import Component from '@glimmer/component';
import { camelize } from '@ember/string';
import { action, set } from '@ember/object';
import unEscapeSpecialChars from 'freshservice/utils/unescape-special-chars';
import htmlSanitize from 'freshservice/utils/html-sanitize';
import { inject as service } from '@ember/service';

const ATTACHMENT_FIELD_TYPE = 1014;
const LOOKUP_FIELD_TYPES = [501, 502];
const CUSTOM_URL_FIELD_TYPE = 1009;

export default class AppComponentsDescriptionEofComponent extends Component {
	@service currentAccount;

	get canShowSeparator() {
		const eofData = this.args.eofData;
		return eofData.field_data.length && (eofData.asset_data.assets_form_data?.length || Object.keys(eofData.software_data).length);
	}

	get fieldsData() {
		let eofData = this.args.eofData.field_data;
		eofData.forEach((field) => {
			if (field.type === ATTACHMENT_FIELD_TYPE) {
				field['attachments'] = field.value.map((attachment) => this.camelizeKeys(attachment));
				field['truncatedAttachments'] = [];
				if (field['attachments'].length > 3) {
					field['truncatedAttachments'] = field['attachments'].slice(0, 3);
					field['showMoreCount'] = field['attachments'].length - 3;
				}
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
		return eofData;
	}

	get custom_url_type(){
		return CUSTOM_URL_FIELD_TYPE;
	}

	@action
	loadMoreAttachments(field) {
		if (field.showMoreCount > 0) {
			set(field, 'showMoreCount', 0);
		} else {
			set(field, 'showMoreCount', field['attachments'].length - 3);
		}
	}

	camelizeKeys(object) {
		return Object.keys(object).reduce((acc, key) => {
			acc[camelize(key)] = object[key];
			return acc;
		}, {});
	}
}
