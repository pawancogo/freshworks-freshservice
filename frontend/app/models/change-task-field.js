import EntityTaskModel from './entity-task-field';
import { belongsTo, hasMany } from '@ember-data/model';

export default class ChangeTaskFieldModel extends EntityTaskModel {
	@belongsTo('change-task-field', {
		async: false,
		inverse: 'fields'
	}) parent;

	@hasMany('change-task-field', {
		async: false,
		inverse: 'parent'
	}) fields;
}
