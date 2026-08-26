import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { action, set } from '@ember/object';
import { alias } from 'macro-decorators';

export default class AdminStatusSupportPhoneNumberComponent extends Component {
  @alias('args.model.settings.support') support;

  @tracked phoneNumber;

  @service libphonenumber;

	constructor() {
		super(...arguments);
    try {
      const contactNum = this.libphonenumber.parsePhoneNumberWithError(this.support.phone_number);
      if (contactNum) {
        this.setPhoneNumber(`+${contactNum.countryCallingCode}`, contactNum.country, contactNum.nationalNumber, false);
      }
    } catch (error) {
      this.setPhoneNumber('', '', '', false);
    }
	}

  setPhoneNumber(ext, countryCode, number, readOnly) {
    set(this, 'phoneNumber', {
      ext,
      countryCode,
      number,
      fullNumber: this.support.phone_number,
      readOnly
    });
  }

  getExt(ext) {
    if(ext) {
      return ext.includes('+') ? ext : `+${ext}`;
    }
    return '';
  }

  @action
  onNumberChange(event) {
    const number = event.target.value;
    set(this.support, 'phone_number', `${this.getExt(this.phoneNumber.ext)}${number}`);
    this.setPhoneNumber(this.phoneNumber.ext, this.phoneNumber.countryCode, number, false);
  }

  @action
  onUpdateContactExt(country) {
    const number = country?.ext ? this.phoneNumber.number : '';
    set(this.support, 'phone_number', `${this.getExt(this.ext)}${number}`);
    this.setPhoneNumber(country?.ext, country?.countryCode, number, false);
  }
}
