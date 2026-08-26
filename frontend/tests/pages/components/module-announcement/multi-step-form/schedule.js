import {
  create, text, isVisible, property, collection, clickable
} from 'ember-cli-page-object';

import FormFields from 'freshservice/tests/pages/components/utils/form-fields';

const SELECTORS = {
	'START_DATE': '[data-test-field-name="visibleFrom"]',
	'END_DATE': '[data-test-field-name="visibleTill"]',
	'DATE_DROPDOWN': '.date-field-wrapper .ember-basic-dropdown-trigger',
	'TIME_DROPDOWN': '.time-picker-wrapper .ember-basic-dropdown-trigger',
	'TIME_FIRST_OPTION': '.time-picker-wrapper .ember-basic-dropdown-content li:first-child',
	'YEAR_DROPDOWN': '.calendar-dropdown-year .ember-basic-dropdown-trigger',
	'YEAR_OPTION': '.calendar-dropdown-year li.ember-power-select-option'
}

export default create({
	startDate:{
		scope: SELECTORS.START_DATE,
		isVisible: isVisible(),
		dateDropdownTrigger:{
			scope: SELECTORS.DATE_DROPDOWN,
			click: clickable()
		},
		yearDropdownTrigger:{
			scope: SELECTORS.YEAR_DROPDOWN,
			click: clickable()
		},
		yearOptions: collection(SELECTORS.YEAR_OPTION, {
			text: text()
		}),
		getDateData: () => FormFields.getDataForField('visibleFrom'),
		isDateDisabled: date => property('disabled', `[data-date="${date}"]`).get()
	},
	endDate:{
		scope: SELECTORS.END_DATE,
		isVisible: isVisible(),
		getDateData: () => FormFields.getDataForField('visibleTill'),
		setDate: date => FormFields.calendarSelectSingleDate('visibleTill', date),
		timeDropdownTrigger:{
			scope: SELECTORS.TIME_DROPDOWN,
			click: clickable()
		},
		firstTimeOption:{
			scope: SELECTORS.TIME_FIRST_OPTION,
    	text: text(),
		}
	}
});
