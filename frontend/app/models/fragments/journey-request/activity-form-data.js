import Fragment from 'ember-data-model-fragments/fragment';
import { fragment } from 'ember-data-model-fragments/attributes';

export default class ActivityFormData extends Fragment {

  @fragment('fragments/custom-field-base') customFields;
  
}
