import optionsComponent from 'ember-power-select/components/power-select/options';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';

export default class LicenseDropdownComponet extends optionsComponent {
  @service intl;

  getDefaultAvailableLicenceText(option) {
    let count = option.available_license_count;
    if(count === null) {
      count = this.intl.t('fs.applications.detail.visuals.unlimited');
    }

    return `${this.intl.t('fs.common.placeholders.available_license')} : ${count}`;
  }

  @action
  getAvailableLicenseText(option) {
    return option.available_license_text || this.getDefaultAvailableLicenceText(option);
  }
}
