import Component from '@ember/component';
import { inject as service } from '@ember/service';
import { helpdeskDateFormats } from 'freshservice/constants/date-time';
import { get, set, action } from '@ember/object';

export default class DateFieldComponent extends Component {
  @service intl;
  @service currentAccount;

  dateFieldOptions = undefined;

  constructor() {
    super(...arguments);
    this.setDateOptions();
  }

  setDateOptions() {  
    set(this, 'dateFieldOptions', {
      'dateFormat': helpdeskDateFormats[get(this, 'currentAccount.dateFormat')],
      'allowClear': true
    });
  }

  @action
  updateField(field) {
    set(field, 'errors', '');
  }
}
