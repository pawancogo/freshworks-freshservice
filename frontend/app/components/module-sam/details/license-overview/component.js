import Component from '@ember/component';
import { computed, get } from '@ember/object';
import { inject as service } from '@ember/service';

// constants
const RENEWAL = 'renewal';

// utils
import TimeUtil from 'freshservice/utils/time-util';

export default Component.extend({

  classNames: ['license-overview-container summary-sections'],

  currentAccount: service(),
  dateTimeFormats: service(),
  moment: service(),

  totalContractValue: computed('data.total_contract_value', function() {
    return get(this, 'data.total_contract_value')
      ? `${get(this, 'currentAccount.currencySymbol')}${get(this, 'data.total_contract_value')}`
      : '-';
  }),

  expiryLabel: computed('data.exp_or_renewal_type', function() {
    return get(this, 'data.exp_or_renewal_type') === RENEWAL
      ? get(this, 'intl').t('fs.applications.detail.visuals.upcoming_renewal')
      : get(this, 'intl').t('fs.applications.detail.visuals.upcoming_expiry');
  }),

  formattedDate: computed('data.exp_or_renewal_date', function() {
    let format = this.dateTimeFormats.getFormat['dateWithoutDay'];
    let expiryDate = get(this, 'data.exp_or_renewal_date');

    return expiryDate
      ? TimeUtil.formatDate(expiryDate, format, get(this, 'moment'))
      : '-';
  }),

  expiryNote: computed('data.exp_or_renewal_date', function() {
    let expiryDate = get(this, 'data.exp_or_renewal_date');
    let diffInDays = '';

    if (expiryDate) {
      diffInDays = TimeUtil.daysFromNow(expiryDate, get(this, 'moment'));
		}

		const cardinality = +diffInDays === 1 ? "singular" : "plural";
		const expiryDaysText = this.intl.t(`fs.pluralize.sam_licence_expiry_${cardinality}`, { days: diffInDays });

    return (diffInDays !== '') && (diffInDays < 31) ? `(${expiryDaysText})` : '';
  })

});
