import EntityTaskModel from './entity-task-field';
import { belongsTo, hasMany } from '@ember-data/model';

export default class ReleaseTaskFieldModel extends EntityTaskModel {
	@belongsTo('release-task-field', {
		async: false,
		inverse: 'fields'
	}) parent;

	@hasMany('release-task-field', {
		async: false,
		inverse: 'parent'
	}) fields;
}