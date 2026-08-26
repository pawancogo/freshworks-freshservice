import classic from 'ember-classic-decorator';
import FormatValidator from 'ember-cp-validations/validators/format';

import { isEmpty, isPresent } from '@ember/utils';
import { inject as service } from '@ember/service';
import { OBJECT_UTILS } from 'freshservice/utils/common';

@classic
export default class CustomEmailValidator extends FormatValidator {
  @service intl;

  getEmail(email) {
    // if it is null, then it a direct email id or does not follow the syntax <example@example.com>
    let extractedValue = email.match('<(.*)>');
    return isEmpty(extractedValue) ? email : extractedValue[1];
  }

  validateOver(value = [], options) {
    let isValid = true;

    // using normal loop to break if any of the value is invalid and send an error object
    for(let i = 0; i < value.length; i++) {
      let entity = value[i];

      try {
        if((OBJECT_UTILS.isObject(entity) && ('id' in entity)) || (typeof entity === 'number')) continue;

        let email;

        // extract email
        if(OBJECT_UTILS.isObject(entity) && isPresent(options?.extractFrom)) {
          email = entity[options?.extractFrom];
        } else if(typeof entity === 'string') {
          // lookupprefetch url is used
          email = entity;
        }

        // check if email length is valid
        if(email.length > options?.maxLength) {
          isValid = this.intl.t('fs.validation.max_length_validations', { max_length: options?.maxLength });
          break;
        }

        // result should be a boolean, otherwise email is invalid and validator has returned error message string
        let result = super.validate(this.getEmail(email), options);
        if(typeof result === 'string') {
          isValid = this.intl.t(`fs.validation.${options?.multiple ? 'invalid_emails' : 'invalid_email'}`);
          break;
        }

      } catch (e) {
        isValid = this.intl.t('fs.errors.something_went_wrong');
        break;
      }
    }

    return isValid;
  }

  validate(value, options = {}) {
    value = options?.multiple ? value : [value];

    // if value is not present we can validate as true
    let noValue = (value !== undefined) && (value.length === 0 || !value.every(x => isPresent(x)));

    return noValue || this.validateOver(value, options);
  }
}