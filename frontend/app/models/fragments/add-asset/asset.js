import { attr } from '@ember-data/model';
import { computed } from '@ember/object';
import { validator, buildValidations } from 'ember-cp-validations';
import Fragment from 'ember-data-model-fragments/fragment';

const Validations = buildValidations({
	name: validator('presence', {
		presence: true,
		ignoreBlank: true,
		messageKey: 'fs.validation.field_required'
	}),
	serial_number: validator('presence', {
		presence: computed('model.assetRequiredField.serialNumber', function() {
			return this.model.assetRequiredField.serialNumber || false;
		}),
		disabled: computed.not('model.assetRequiredField.serialNumber'),
		ignoreBlank: false,
		messageKey: 'fs.validation.field_required'
	}),
	asset_tag: validator('presence', {
		presence: computed('model.assetRequiredField.assetTag', function() {
			return this.model.assetRequiredField.assetTag || false;
		}),
		disabled: computed.not('model.assetRequiredField.assetTag'),
		ignoreBlank: false,
		messageKey: 'fs.validation.field_required'
	})
});

export default class Asset extends Fragment.extend(Validations) {
	@attr('string') name;
	@attr('string') serial_number;
	@attr('string') asset_tag;
}
