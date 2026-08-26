import Model, { attr } from '@ember-data/model';
import { validator, buildValidations } from 'ember-cp-validations';


const Validations = buildValidations({
	project: validator('presence', true),
	storyType: validator('presence', true),
	name: validator('presence', true),
	description: validator('length', {
		max: 20000,
		messageKey: 'fs.integrations.pivotal_tracker.description_length'
	})
});
export default class PivotalTrackerModel extends Model.extend(Validations) {
	@attr() project;
	@attr('string') storyType;
	@attr('string') name;	//subject
	@attr('string') description;
}