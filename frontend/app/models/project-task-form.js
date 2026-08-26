import Model, { attr } from '@ember-data/model';
import { hasMany } from 'ember-data/relationships';

export default class ProjectTaskFormModel extends Model {
	@attr('string') name;
	@attr('string') formId;
	@hasMany('project-task-field') fields;
}
