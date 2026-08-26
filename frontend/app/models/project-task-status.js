import Model, { attr } from '@ember-data/model';

export default class ProjectTaskStatusModel extends Model {
	@attr('string') label;
	@attr('string') name;
}