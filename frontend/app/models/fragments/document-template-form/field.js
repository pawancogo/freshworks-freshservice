import { attr } from '@ember-data/model';
import Fragment from 'ember-data-model-fragments/fragment';
import { alias } from 'macro-decorators';

export default class DocumentTemplateFormFieldFragment extends Fragment {
	@attr('string') _id;
	@attr('string') label;
	@attr('string') name;
	@attr('boolean') required;
	@attr('string') type;
	@attr('number') position;
	@attr('array', {
		defaultValue() {
			return [];
		}
	}) choices;
	@attr('raw', {
		defaultValue() {
			return {};
		}
	}) field_options;
	@alias('field_options') fieldOptions;
	@attr('array', {
		defaultValue() {
			return [];
		}
	}) deleted_choice_ids;
}

