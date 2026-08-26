import Field from 'ember-dynamic-form/models/field';
import { attr, belongsTo, hasMany } from '@ember-data/model';

export default class TimeEntryFormFieldModel extends Field {
	@attr("boolean") default;

	@attr() choicesHash;

	@attr("string") domType;
	@attr("string") columnName;

	@belongsTo('time-entry-form-field', {
		async: false,
		inverse: 'fields'
	}) parent;

	@hasMany('time-entry-form-field', {
		async: false,
		inverse: 'parent'
	}) fields;
}
