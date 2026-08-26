import { getMinDate, getMaxDate } from 'freshservice/constants/date-time';

/**
 * @description Form schema for Work Dates fields in Releases details page, confirmation modal
 * @param {String} accountDateFormat: User account date format (ex: "DD MMM, YYYY")
 * @param {Boolean} twentyFourHrFormat: True if user time format is 24hr
 * @param {Object} intl: intl service instance
 * @returns
 */
const WORK_DATES_FORM_SCHEMA = (accountDateFormat, twentyFourHrFormat, intl) => {
	const minDate = getMinDate(); 	// Defaults to 01-Jan-1900
	const maxDate = getMaxDate(10); // Set to 10 years from now

	return {
		fields: [
			{
				editable: true,
				name: 'workStartDate',
				inputType: 'date-time-split-field',
				fieldClasses: 'work-start-date-field',
				label: intl.t('fs.releases.details.work_start_date'),
				fieldOptions: {
					dateFormat: accountDateFormat,
					allowClear: false,
					minDate,
					maxDate,
					firstOption: '00:00',
					lastOption: '00:00',
					step: '00:15',
					twentyFourHrFormat,
					placeholder: accountDateFormat
				}
			},
			{
				editable: true,
				name: 'workEndDate',
				inputType: 'date-time-split-field',
				fieldClasses: 'work-end-date-field',
				label: intl.t('fs.releases.details.work_end_date'),
				fieldOptions: {
					dateFormat: accountDateFormat,
					allowClear: false,
					minDate,
					maxDate,
					firstOption: '00:00',
					lastOption: '00:00',
					step: '00:15',
					twentyFourHrFormat,
					placeholder: accountDateFormat
				}
		}]
	};
};

export {
	WORK_DATES_FORM_SCHEMA
}
