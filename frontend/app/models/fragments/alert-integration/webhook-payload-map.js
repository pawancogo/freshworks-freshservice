import { attr } from '@ember-data/model';
import { isArray } from '@ember/array';
import { fragmentOwner } from 'ember-data-model-fragments/attributes';
import Fragment from 'ember-data-model-fragments/fragment';
import { buildValidations, validator } from 'ember-cp-validations';
import { uuid } from 'freshservice/helpers/uuid';

const Validations = buildValidations({
	source: validator('presence', true),
});

export default class IntegrationWebhookPayloadMapFragment extends Fragment.extend(Validations) {
	@attr('string', {
		defaultValue() {
			return 'field-' + uuid();
		}
	}) _id;

	@attr('string', {
		readOnly: true,
		defaultValue(model) {
			/**
			 * Here we are finding the parent model attr key in fragments/alert-integration/payload-mappings.js.
			 * For validation in this model we need it.
			 * For additional_info we need validate field_name.
			 */
			let parentKey = '';
			model.payload_mappings.eachAttribute( attr => {
				const frag = model.payload_mappings[attr];
				let isExist = false;
				if( frag === model) {
					isExist = true;
				} else if(isArray(frag)) { // additional_info && tags
					isExist = !!frag.find(childFrag => childFrag === model);
				}
				isExist && (parentKey = attr);
			});
			return parentKey;
		}
	}) parentKey;

	@attr('string', {
		readOnly() { return this.model.parentKey !== 'additional_info'}
	}) field_name;

	@attr('string') source;

	@fragmentOwner() payload_mappings;
}
