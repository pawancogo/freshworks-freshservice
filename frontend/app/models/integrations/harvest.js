import Model, { attr } from '@ember-data/model';
import { validator, buildValidations } from 'ember-cp-validations';


const Validations = buildValidations({
	client: validator('presence', true),
	project: validator('presence', true),
	task: validator('presence', true),
});

export default class HarvestModel extends Model.extend(Validations) {
	@attr('string') client;
	@attr('string') project;
	@attr('string') task;
}
