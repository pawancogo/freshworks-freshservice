/**
 * COMMON COMPONENT FOR SHOWING PHONE NUMBER.
 * It consists of 2 fields
 * 1.) Drop down with country flags and extensions
 * 2.) Input box for entering the number.
 *
 * The component uses a third party library for validating the phone number ie. libphonenumber js
 *
 * <UiComponents::PhoneNumber
 * @phone = {{user.phoneClone}}
 * @onUpdateContactExt = {{fn this.onUpdateContactExt user 'work'}}
 * @onNumberChange = {{this.enableSaveBtn}}
 * @label = "{{t "fs.oncall_schedule.shift.update_invalid_ph.work_phone"}}" />
 */
import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { A } from '@ember/array';
import { inject as service } from '@ember/service';

const BASIC_PHONE_NUMBER_REGEX = /^[0-9]+$/;
export default class PhoneNumberComponent extends Component {

	countries = A([]);

	@service('libphonenumber') libphonenumberService;
	@service flashMessages;
	@service  intl;

	@tracked selectedCountryCode = null;
	@tracked errorMsg = "";
	@tracked showError = false;

	constructor() {
		super(...arguments);
		if(!this.libphonenumberService.taskInstance.isRunning){
			this.countries = this.libphonenumberService.getCountryWithExt();
			if(this.args.phone.countryCode && this.args.phone.ext) {
				this.selectedCountryCode = {
					'countryCode': this.args.phone.countryCode || '',
					'ext': this.args.phone.ext || '',
					'flag': this.args.phone.countryCode?.toLowerCase() || ''
				}
			}
		}else{
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}

	errorMessage(msg, isNotExt){
		//Todo: Need to handle this in more proper way and return return everything showError, errorMsg`, ... instead of mixing.
		this.showError = true;
		this.errorMsg = msg;
		return {
			phone: !isNotExt,
			ext: isNotExt
		};
	}

	searchExtension(country, term){
		return `${country.countryCode} ${country.ext}`.indexOf(term.toUpperCase());
	}

	@action
	validateNumber(ext, num, fullNumber){
		if(!ext || !num) {
			const msg = !ext && !num ? 'fs.common.phone_number_validation_error.phone_required' :
									!ext && num ? 'fs.common.phone_number_validation_error.country_code_required' :
									'fs.common.phone_number_validation_error.phone_required';
			if(!ext && !num && this.args.isNotRequired) {
				this.errorMsg = '';
				this.showError = false;
				return false;
			}
			return this.errorMessage(msg, !ext);
		}
		let contactNum =  ext + num;
		if(this.args.disallowSpecialCharacters && !BASIC_PHONE_NUMBER_REGEX.test(num)) {
			return this.errorMessage('fs.common.phone_number_validation_error.contains_special_character');
		}
		try {
			const phoneNumber = this.libphonenumberService.parsePhoneNumberWithError(fullNumber || contactNum, this.selectedCountryCode?.countryCode);
			if(!this.libphonenumberService.isPossiblePhoneNumber(phoneNumber.number)){
				const msg = 'fs.common.phone_number_validation_error.not_valid';
				return this.errorMessage(msg);
			}
		}catch (error) {
			if (this.libphonenumberService.isErrorInstanceOfParseError(error)) {
				const msg = 'fs.common.phone_number_validation_error.contains_special_character';
				return this.errorMessage(msg);
			} else {
				throw error;
			}
		}
		this.errorMsg = '';
		this.showError = false;
		return false;
	}

	@action
	onSelectedCountryCode(country){
		this.selectedCountryCode = country;
		this.args.onUpdateContactExt?.(country);
	}
}
