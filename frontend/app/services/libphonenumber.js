/**
 * Before using the service, please make sure to load the dynamic library
 * where this service method is needed.
 */
import Service from '@ember/service';
import { task } from "ember-concurrency";
import autoImportLibPh from 'freshservice/utils/dynamic-auto-imports/libphonenumber';

const DEFAULT_COUNTRY = 'US';
export default class PhoneValidationService extends Service{
	
	libphonenumber = null;
	taskInstance = null;
	
	constructor() {
		super(...arguments);
		if(!this.libphonenumber){
			this.taskInstance = this.loadLibTask.perform();
		}
	}
	
	@task(function* () {
		const module = yield autoImportLibPh();
		this.libphonenumber = module;
	}).drop()loadLibTask;
	
	isPossiblePhoneNumber(number) {
		return number ? this.libphonenumber.isPossibleNumber(number, DEFAULT_COUNTRY) : false;
	}
	
	parsePhoneNumberWithError(number, countryCode) {
		return countryCode ? this.libphonenumber.parsePhoneNumberWithError(number, countryCode) : this.libphonenumber.parsePhoneNumberWithError(number);
	}
	
	getCountryCallingCode(countryCode) { 
		return this.libphonenumber.getCountryCallingCode(countryCode);
	}
	
	getCountries(){
		return this.libphonenumber.getCountries();
	}
	
	isErrorInstanceOfParseError(error) {
		return error instanceof this.libphonenumber.ParseError;
	}
	
	getCountryWithExt(){
		let countryList = this.libphonenumber.getCountries();
		return countryList.map((country) =>{
			let code = "+"+this.libphonenumber.getCountryCallingCode(country);
			return {"countryCode": country, "ext": code, "flag": country.toLowerCase()};
		});
	}
	
}
