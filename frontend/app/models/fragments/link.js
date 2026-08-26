import { attr } from '@ember-data/model';
// eslint-disable-next-line ember/no-computed-properties-in-native-classes
import { computed } from '@ember/object';
import { buildValidations, validator } from 'ember-cp-validations';
import Fragment from 'ember-data-model-fragments/fragment';

// eslint-disable-next-line
const URL_REGEX = /^((https?|ftp):\/\/)?((([a-z\d]([a-z\d-]*[a-z\d])?\.)+[a-z]{2,}|localhost)(:\d+)?(\/[-a-z\d%_.~+]*)*(\?[;&a-z\d%_.~+=-]*)?(\#[-a-z\d_]*)?)$/i;

const Validations = buildValidations({
	label: {
		validators: [
			validator('presence', {
				presence: true,
				disabled: computed('model.{url,is_optional}', function() {
					const { is_optional, url } = this.model;
					return is_optional ? !url : false;
				})
			}),
			validator('length', {
				max: 50
			})
		]
	},
	url: {
		validators: [
			validator('presence', {
				presence: true,
				disabled: computed('model.{label,is_optional}', function() {
					const { is_optional, label } = this.model;
					return is_optional ? !label : false;
				})
			}),
			validator('format', {
				messageKey: 'fs.validation.invalid_link',
				allowBlank: true,
				type: 'url',
				regex: URL_REGEX
			})
		]
	},
});

export default class Link extends Fragment.extend(Validations) {
	@attr('string') label;
	@attr('string') url;
	@attr('boolean', {
		defaultValue() {
			return false;
		}
	}) is_optional;


	get isLinkInvalid() {
		return !(this.label || this.url);
	}
}
