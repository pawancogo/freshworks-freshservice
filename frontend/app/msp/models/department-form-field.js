import { attr, belongsTo, hasMany } from '@ember-data/model';
import Field from 'ember-dynamic-form/models/field';
// eslint-disable-next-line ember/no-computed-properties-in-native-classes
import { alias } from '@ember/object/computed';

export default class DepartmentFormFieldModel extends Field {

	@attr('string') type;
	@alias('type') fieldType;
	@attr("string") dom_type;
	@attr("boolean") default;

	@belongsTo('department-form-field', {
		async: false,
		inverse: 'fields'
	}) parent;

	@hasMany('department-form-field', {
		async: false,
		inverse: 'parent'
	}) fields;

	get defaultField() {
		return this.default;
	}
}