import Fragment from 'ember-data-model-fragments/fragment';
import { attr } from '@ember-data/model';
import { fragment } from 'ember-data-model-fragments/attributes';
import { alias } from '@ember/object/computed';
import { A } from '@ember/array';

export default class ChildItem extends Fragment {

	@attr('number') service_item_id;
	@attr('number') formId;
	@attr('number', { defaultValue: 1 }) quantity;

	@fragment('fragments/service-request/dynamic/custom-field-base', { polymorphic: true, typeKey: '$service_item_id' }) custom_fields;

	@alias('custom_fields') customField;

	@attr('raw', {
		defaultValue() {
			return A([])
		}
	}) copiedFields;

	@attr('raw', {
		defaultValue() {
			return A([])
		}
	}) attachments;

	@attr('raw', {
		defaultValue() {
			return A([])
		}
	}) cloudAttachments;
}
