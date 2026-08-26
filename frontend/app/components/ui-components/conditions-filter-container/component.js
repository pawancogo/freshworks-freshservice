import Component from "@glimmer/component";
import {
	getMaxDate,
	getMinDate,
	helpdeskDateFormats,
} from 'freshservice/constants/date-time';
import { inject as service } from '@ember/service';
import {
	SET_DATE_FIELDS,
} from 'freshservice/constants/common/export_module_fields';

export default class UiComponentsConditionsFilterContainerComponent extends Component {
	@service currentAccount;
	@service intl;
	@service moment;

	dateFormat = helpdeskDateFormats[this.currentAccount.dateFormat];
	dateFields = SET_DATE_FIELDS;

	dateFieldOptionDefault = {
		allowClear: false,
		translations: {
			cancel: this.intl.t('fs.common.cancel'),
			update: this.intl.t('fs.common.update'),
			clear: this.intl.t('fs.common.clear'),
			month: this.intl.t('fs.common.month'),
			year: this.intl.t('fs.common.year'),
		},
		defaultValue: {
			from: this.moment.moment().
					subtract(1, 'months').
					startOf('day').
					locale('en').
					toISOString(),
			to: this.moment.moment().startOf('day').locale('en').toISOString(),
		},
		minDate: getMinDate(2011),
		maxDate: getMaxDate(5),
		dateFormat: this.dateFormat,
	};

	dateFieldOptionNoFuture = {
		...this.dateFieldOptionDefault,
		maxDate: getMaxDate(),
	}

	// temporary fix for https://github.com/cibernox/ember-power-select/issues/1130
	// this will be removed once we upgrade to newer ember-power-select
	initComponent(container, [type]) {
		if(container) {
			switch (type) {
				case 'choicelist':
				case 'autocomplete':
				{
					container?.querySelector('input')?.focus();
				}
			}
		}
	}
}
