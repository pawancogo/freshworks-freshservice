import moment from 'moment';
import classic from 'ember-classic-decorator';
import BaseValidator from 'ember-cp-validations/validators/base';

import { assert } from '@ember/debug';
import { isPresent } from '@ember/utils';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';

import { timeZoneMap } from 'freshservice/constants/date-time';
import { camelCaseToSnakeCase } from 'freshservice/utils/common';

@classic
export default class IsoDateTimeValidator extends BaseValidator {
  @service intl;
  @service moment;
  @service currentUser;
  @service currentAccount;

  /*
      buffer option is provided to handle 'on' validation which is 'now'. When we have an initial date time set on the model and perform validation.
      There is a possibility that the user might have been idle on the form for few mins.
      Now, when clicking on save it will return a new current date time value, which will be always greater than the initial value set on the model.
      To handle this scenatio buffer minutes can be given to bypass the validation within the speculated time
      Use buffer only if you have initial value set on the model
  */
  @tracked buffer = 5;
  @tracked timeZone = '';
  @tracked precision = 'date';

  @tracked validationType = null;
  @tracked validationValue = null;

  types = ['before', 'onOrBefore', 'after', 'onOrAfter'];

  get isPrecisionTime() {
    return this.precision === 'time';
  }

  format() {
    let dateFormat = this.currentAccount.accountDateFormat;
    let timeFormat = `${this.currentAccount.accountDateFormat} ${this.currentUser.userTimeFormat}`;

    return this.isPrecisionTime ? timeFormat : dateFormat;
  }

  getValidationValue(modelValue) {
    // the value received from API should be valid ISO8601 in UTC or with timezone offset
    if((typeof modelValue === 'string') && modelValue !== 'now' && modelValue.length !== 24 && modelValue.length !== 25) {
      assert('Should be valid ISO8601 format');
      // eslint-disable-next-line
      console.warn({
        validUTC: isPresent(this.timeZone) ? moment.tz(this.timeZone).toISOString() : this.moment.moment().toISOString(),
        validNonUTC: isPresent(this.timeZone) ? moment.tz(this.timeZone).format() : this.moment.moment().format()
      });
    }

    let currentDateTime = isPresent(this.timeZone) ? moment.tz(this.timeZone).seconds(0) : this.moment.moment().seconds(0);
    let selectedCurrentDateTime = isPresent(this.timeZone) ? moment.tz(modelValue, this.timeZone) : this.moment.moment(modelValue);
    let selectedStartOfDate = isPresent(this.timeZone) ? moment.tz(modelValue, this.timeZone).startOf('day') : this.moment.moment(modelValue).startOf('day');

    return modelValue === 'now' ? currentDateTime : (this.isPrecisionTime ? selectedCurrentDateTime : selectedStartOfDate);
  }

  getErrorMessage() {
    let dateTime = this.validationValue.format(this.format());
		let errorMsgPath = this.options?.getMessageKey?.(this.validationType) || `fs.validation.date_time_errors.${camelCaseToSnakeCase(this.validationType)}_${this.precision}`;
    return this.intl.t(errorMsgPath, { dateTime });
  }

  getValidationType(options = null) {
    let type = this.types.filter(type => Object.keys(options).includes(type));

    if(!type.length) assert(`Should be one of the values ${this.types} for the validator to work`);

    return type[0];
  }

  validateAgainst(selectedValue) {
    if(!selectedValue) return true;

    selectedValue = isPresent(this.timeZone) ? moment.tz(selectedValue, this.timeZone) : this.moment.moment(selectedValue);

    switch(this.validationType) {
      case 'before':
        return selectedValue.isBefore(this.validationValue);
      case 'onOrBefore':
        return selectedValue.isBefore(this.validationValue) || // check before only
                selectedValue.seconds(0).format() === this.validationValue.seconds(0).format() || // check exact minute (form submission completed within minute)
                  selectedValue.seconds(0).isBefore(this.validationValue.clone().add(this.buffer, 'minutes')); // check 'on' with buffer
      case 'after':
        return selectedValue.isAfter(this.validationValue);
      case 'onOrAfter':
        return selectedValue.isAfter(this.validationValue) || // check after only
                selectedValue.seconds(0).format() === this.validationValue.seconds(0).format() || // check exact minute (form submission completed within minute)
                  selectedValue.seconds(0).isAfter(this.validationValue.clone().subtract(this.buffer, 'minutes')); // check 'on' with buffer
      default:
        return true;
    }
  }

  validate(value = undefined, options) {
    // values from date pickers are always UTC
    if((typeof value === 'string') && !value.includes('Z')) {
      assert('Should be valid UTC, the validator will only work if utc is ignored in fieldOptions');
    }

    this.buffer =
			Number.isInteger(options?.buffer) && options?.buffer >= 0
				? options?.buffer
				: this.buffer;
    this.precision = options?.precision || this.precision;
    this.timeZone = ((options?.timeZone in timeZoneMap) && timeZoneMap[options?.timeZone]) || this.timeZone;

    this.validationType = this.getValidationType(options);
    this.validationValue = this.getValidationValue(options[this.validationType]);

    return (options?.ignoreWhen && options?.ignoreWhen(...arguments)) || this.validateAgainst(value) || this.getErrorMessage();
  }
}
