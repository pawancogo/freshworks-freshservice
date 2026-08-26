const LOANER_LOCATION_FIELD_CONFIG = (locationOptions, intl) => {
	return {
		name: 'locationId',
		label: intl.t('fs.common.location'),
		editable: true,
		fieldOptions: {
			allowClear: true,
		},
		renderInPlace: true,
		inputType: locationOptions.length ? 'power-select-field' : 'auto-complete',
		optionLabelPath : 'name',
		getChoices: locationOptions.length ? [...locationOptions] : []
	}
};

const LOANER_DATE_FIELDS_CONFIG =  (accDateFormat, isTwentyFourHrFormat, intl, moment) => {
	return [
		{
			name: 'slotAvailability',
			inputType: 'render-component',
			fieldOptions: {
				componentPath: 'module-service-request/detail/slot-availability'
			},
			fields: [
				{
					name: 'fromDate',
					label: intl.t('fs.common.from'),
					editable: true,
					required: true,
					inputType: 'date-time-split-field',
					fieldClasses: 'from-date',
					fieldOptions: {
						dateFormat: accDateFormat,
						minDate: moment().add(-1, 'days'),
						placeholder: {
							date: "",
							time: intl.t('fs.common.placeholders.time'),
						},
						allowClear: false,
						triggerUpdate: true,
						step: '00:30',
						twentyFourHrFormat: isTwentyFourHrFormat
					}
				},
				{
					name: 'toDate',
					label: intl.t('fs.common.form_field_end_date_to'),
					editable: true,
					required: true,
					inputType: 'date-time-split-field',
					fieldClasses: 'to-date',
					fieldOptions: {
						dateFormat: accDateFormat,
						minDate: moment().add(-1, 'days'),
						placeholder: {
							date: "",
							time: intl.t('fs.common.placeholders.time'),
						},
						allowClear: false,
						triggerUpdate: true,
						step: '00:30',
						twentyFourHrFormat: isTwentyFourHrFormat
					}
				},
				{
					name: 'availAsset',
					label: intl.t('fs.request_items.catalog_detail.loaner_sr.availed_asset'),
					editable: false,
					hidden: true,
					required: true,
					inputType: 'text-field'
				}
			]
		}
	];
};

export {
	LOANER_DATE_FIELDS_CONFIG,
	LOANER_LOCATION_FIELD_CONFIG
};
