import { isBlank } from '@ember/utils';
import { attr } from '@ember-data/model';
import { computed } from '@ember/object';

import Field from 'ember-dynamic-form/models/field';

export default class EntityTaskFieldModel extends Field {
    @attr('string') domType;
    @attr({}) choicesHash;
    @attr('boolean', { defaultValue: true }) renderInPlace;
    @attr('raw') choices;
    @attr('boolean') default;
    
    @computed('domType', 'fieldOptions')
    get inputType() {
        if (this.fieldOptions?.formula === 'true') {
            return 'formula-field';
        }

        let fieldType = this.domType;
        if (this.domType === 'dropdown_blank') fieldType = 'dropdown';
        else if(this.domType === 'big_number') fieldType = 'number';
        else if (this.domType === 'date' && !this.fieldOptions.date_only) fieldType = 'date_time_split';
        if (isBlank(this.fieldMap[fieldType])) return '';
        return this.fieldMap[fieldType]['single']
    }
}