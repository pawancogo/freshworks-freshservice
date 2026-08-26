import Transform from '@ember-data/serializer/transform';

import { isPresent } from '@ember/utils';
import { inject as service } from '@ember/service';
import TimeUtil from 'freshservice/utils/time-util';

/**

 	@param nullOnEmpty {Boolean}
		* Default Value: false
		* Problem: Different API expects different type of value for clearing the date value in a PUT request
		* Solution: By Default, iso-date transform will return empty string if the value is cleared. 
			But if we want to send as null for clearing the value, nullOnEmpty option should be passed as true

	@param setNullOnEmpty {Boolean}
		* Default Value: false
		* Problem: When deserailizing null responses are converted to 'undefined' which will cause tracking issues in model
		* Solution: By Default, API returns null on iso-date clear action, but transform will return undefined after deserializing. 
			But if we want to set as null after deserialization, setNullOnEmpty option should be passed as true

	@param dateOnly {Boolean}
		* Default Value: false
		* When this is set as true, the data will be processed as YYYY-MM-DD format		

	Understand date formats for below usecases.

	1. Handle data only field

	When date only field is used in ember, the standard is to maintain the same value across all timezones.
	The date only field can be considered like a date of birth value which does not change.
	So the format sent and received should be YYYY-MM-DD. There will be no date shifting.

	Use `dateOnly` param to indicate that this value is dateOnly and 
	the transform will send the date without any time params to the API
	
	* NOTE: Ref Line 52 ad 60 (getStandardDate)
		We will always store and process the date with the time information also. For Date only fields, the format will be UTC (YYYY-MM-DDT00:00:00-<TIMEZONE_OFFSET>)
		Whenever the date is not with time information, we are adding the starting time. Both from the API and to the API before processing the date value

	2. Handle date with time field

	The value sent will be in this format YYYY-MM-DDThh:mm:ss.sTZD
	Date & time shifting will happen as time and timezone information are present
	Shifting is the expected behaviour when this information are present

*/

// TODO: Add an option to consume the date format, the data needed to be sent for API and vice versa
export default class IsoDate extends Transform {
	@service moment;

	_sendEmpty({ nullOnEmpty }) {
		return nullOnEmpty ? null : '';
	}

	_setEmpty({ setNullOnEmpty }) {
		return setNullOnEmpty ? null : undefined;
	}

	serialize(date, options) {
		if(options.dateOnly) {
			date = TimeUtil.getStandardDate({ date, momentService: this.moment });
			return isPresent(date) ? TimeUtil.getDateOnly(date, this.moment) : this._sendEmpty(options);	
		}
		return isPresent(date) ? this.moment.moment(date).locale('en').format() : this._sendEmpty(options);
	}

	deserialize(date, options) {
		if(options.dateOnly) {
			date = TimeUtil.getStandardDate({ date, momentService: this.moment });
			return isPresent(date) ? date : this._setEmpty(options);
		}
		// no conversion is required as addon expects it to be in UTC
		return isPresent(date) ? this.moment.moment(date).locale('en').toISOString() : this._setEmpty(options);
	}
}
