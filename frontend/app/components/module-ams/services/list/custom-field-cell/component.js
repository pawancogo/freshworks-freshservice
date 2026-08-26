import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import TimeUtil from 'freshservice/utils/time-util';
import unEscapeSpecialChars from 'freshservice/utils/unescape-special-chars';

const UTC_DATE_TIME_FORMAT = 'YYYY-MM-DDTHH:mm:ssZ';

export default class ModuleAmsServicesListCustomFieldCellComponent extends Component {

  @service('services') servicesService;
  @service intl;
  @service moment;
  @service dateTimeFormats;

  get isDate() {
    return this.args.value && this.moment.moment(this.args.value, UTC_DATE_TIME_FORMAT, true).isValid();
  }

  get value() {
    let value = this.args.value;
    if(typeof value === 'boolean') {
      value = value ? this.intl.t(`fs.common.yes`) : this.intl.t(`fs.common.no`);
    } else if(this.isDate) {
      value = TimeUtil.getAbsoluteDateTextWithoutSecs(value, this.moment, this.dateTimeFormats);
    } else if (typeof value === 'string') {
			value = unEscapeSpecialChars(value || '');
		}
    return value || '-';
  }
}
