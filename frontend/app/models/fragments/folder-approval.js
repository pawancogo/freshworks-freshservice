import DS from 'ember-data';
import Fragment from 'ember-data-model-fragments/fragment';
import { A } from '@ember/array';
import { alias } from '@ember/object/computed';
import { validator, buildValidations } from 'ember-cp-validations';

const { attr } = DS;

const Validations = buildValidations({
	approverIds: validator('presence', true),
	approvalType: validator('presence', true)
});

export default Fragment.extend(Validations, {
	approval_type: attr('string'),
	approver_ids: attr('raw', {
		defaultValue() {
			return A([])
		}
	}),
	approvalType: alias('approval_type'),
	approverIds: alias('approver_ids'),
});
