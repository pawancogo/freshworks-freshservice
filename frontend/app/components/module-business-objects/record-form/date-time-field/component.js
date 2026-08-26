import Component from '@ember/component';
import { inject as service } from '@ember/service';
import { helpdeskDateFormats } from 'freshservice/constants/date-time';
import { get, set, action } from '@ember/object';

export default class DateTimeFieldComponent extends Component {
  @service intl;
  @service currentAccount;
  @service currentUser;

  dateTimeFieldOptions = undefined;

  constructor() {
    super(...arguments);
    this.setDateTimeOptions();
  }

  setDateTimeOptions() {
    let dateFormat = helpdeskDateFormats[get(this, 'currentAccount.dateFormat')];
    let timeFormat = get(this, 'currentUser.userData.time_format');

    set(this, 'dateTimeFieldOptions', {
      'dateFormat': dateFormat,
      'placeholder': {
        'date': this.intl.t('fs.common.placeholders.date'),
        'time': this.intl.t('fs.common.placeholders.time')
      },
      'allowClear': true,
      'twentyFourHrFormat': timeFormat === '24h',
      'step': "00:01"
    });
  }

  @action
  updateField(field) {
    set(field, 'errors', '');
  }

  @action
  onFieldChange(model, property, value){
    set(model, property, value);
  }
}
