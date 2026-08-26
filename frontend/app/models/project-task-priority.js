import Model, { attr } from '@ember-data/model';

export default class ProjectTaskPriorityModel extends Model {
	@attr('string') name;
	@attr('string') label;
	@attr('string') color;
}
