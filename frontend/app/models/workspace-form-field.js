import { attr, belongsTo, hasMany } from '@ember-data/model';
import Field from 'ember-dynamic-form/models/field';

export default class WorkspaceFormFieldModel extends Field {
	@attr('number') type;
	@attr('string') dom_type;
	@attr('boolean') default;
	@attr('string') parent_of;

	@belongsTo('workspace-form-field', {
		async: false,
		inverse: 'fields',
	})
	parent;

	@hasMany('workspace-form-field', {
		async: false,
		inverse: 'parent',
	})
	fields;

	get defaultField() {
		return this.default;
	}

	get domType() {
		return this.dom_type;
	}
}
