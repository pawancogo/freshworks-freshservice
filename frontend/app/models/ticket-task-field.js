import { belongsTo, hasMany } from '@ember-data/model';
import EntityTaskModel from './entity-task-field';

export default class TicketTaskFieldModel extends EntityTaskModel {
	@belongsTo('ticket-task-field', {
		async: false,
		inverse: 'fields'
	}) parent;

	@hasMany('ticket-task-field', {
		async: false,
		inverse: 'parent'
	}) fields;
}
