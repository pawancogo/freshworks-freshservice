import classic from 'ember-classic-decorator';
import BaseValidator from 'ember-cp-validations/validators/base';

import { inject as service } from '@ember/service';

@classic
export default class CustomDeletedChoiceValidator extends BaseValidator {
  @service intl

  validate(value, options) {
    if(options?.choices) {
        let hasDeletedChoice = options.choices?.some(choice => {
          /**
           * checking any one of the deleted status choices in the list or current status choice in the form matches deleted status, we should throw an error
           */
          return ((Array.isArray(value) && value.find(selectedChoice => selectedChoice == choice.id)) || choice.id == value) && choice.choice_options?.deleted === 'true';
        })
        return hasDeletedChoice ? this.intl.t('fs.errors.deleted_status') : true;
    }
    return true;
  }
}