import Fragment from 'ember-data-model-fragments/fragment';
import { attr } from '@ember-data/model';
import { fragment } from 'ember-data-model-fragments/attributes';

export default class InitiatorData extends Fragment {

  @attr('auto-complete', {
    optionValuePath: 'id',
    optionLabelPath: 'value',
    valueFormat: 'string',
    skipId: true,
    normalizeLabelPath: 'name'
  }) requestFor;

  @fragment('fragments/custom-field-base') customFields;
}
