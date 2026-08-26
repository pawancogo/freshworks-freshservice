import moment from 'moment';
import classic from 'ember-classic-decorator';
import BaseValidator from 'ember-cp-validations/validators/base';

import { inject as service } from '@ember/service';

@classic
export default class DateRangeValidator extends BaseValidator {
  @service intl

  validate(value = {}, options = {}) {
    let fromDate = value && value.from;
    let toDate = value && value.to;
    let parentFieldName = options.parentFieldName;
    let modelFieldValue = parentFieldName && this.model[parentFieldName];
    let parentFieldValue = options.parentFieldValue;

    let isValidRange = fromDate && toDate && moment(fromDate).isValid() && moment(toDate).isValid();

    //If user manually clears the date text from input field, then we need to show the error message
    if((isValidRange && modelFieldValue === parentFieldValue) || modelFieldValue !== parentFieldValue) return true;
    return this.intl.t('fs.validation.field_required');
  }
}