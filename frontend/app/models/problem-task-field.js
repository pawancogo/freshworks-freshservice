import EntityTaskModel from './entity-task-field';
import { belongsTo, hasMany } from '@ember-data/model';

export default class ProblemTaskFieldModel extends EntityTaskModel {
	@belongsTo('problem-task-field', {
		async: false,
		inverse: 'fields'
	}) parent;

	@hasMany('problem-task-field', {
		async: false,
		inverse: 'parent'
	}) fields;
}