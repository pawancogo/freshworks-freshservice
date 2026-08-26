import { attr, belongsTo, hasMany } from '@ember-data/model';
// eslint-disable-next-line ember/no-computed-properties-in-native-classes
import { alias } from '@ember/object/computed';
import RequesterField from 'freshservice/models/requester-field';

export default class MSPRequesterField extends RequesterField {
	@attr('string') name;

	@attr('string') label;
	@attr('string') type;
	@alias('type') fieldType;
	@attr('boolean') default;
	@attr('number') position;
	@attr('string') label_for_requesters;
	@attr('string') placeholder;
	@attr('string') dom_type;
	@attr('boolean') displayed_for_requesters;
	@attr('boolean') requesters_can_edit;

	@attr('boolean') required_for_agents;

	@attr('boolean') required_for_requesters;
	@attr('boolean') editable_in_signup;
	@attr() choices;
	@attr('date', { readOnly: true }) created_at;
	@attr('date', { readOnly: true }) updated_at;
	@attr('string') user_field_group_api_name;

	@belongsTo('requester-field', {
		async: false,
		inverse: 'fields'
	}) parent;

	@hasMany('requester-field', {
		async: false,
		inverse: 'parent'
	}) fields;

	get defaultField() {
		return this.default;
	}

	get dateOnly() {
		return this.dom_type === 'date';
	}
}
