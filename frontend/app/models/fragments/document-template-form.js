import { attr } from '@ember-data/model';
import Fragment from 'ember-data-model-fragments/fragment';
import { fragmentArray } from 'ember-data-model-fragments/attributes';

export default class DocumentTemplateFormFragment extends Fragment {
	@fragmentArray('fragments/document-template-form/field') fields;
	@attr('array') deleted_field_ids;
}

