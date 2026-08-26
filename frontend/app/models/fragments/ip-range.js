import { attr } from '@ember-data/model';
import { buildValidations, validator } from 'ember-cp-validations';
import Fragment from 'ember-data-model-fragments/fragment';

const Validations = buildValidations({
	start: [
		validator('presence', {
			presence: true,
			messageKey: 'fs.validation.invalid_ip_address',
		}),
		validator('ip-address-format'),
	],
	end: [
		validator('presence', {
			presence: true,
			messageKey: 'fs.validation.invalid_ip_address',
		}),
		validator('ip-address-format'),
	],
});

export default class IpRange extends Fragment.extend(Validations) {
	@attr('string') start;
	@attr('string') end;
}
