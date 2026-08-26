import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';

import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import { alias } from 'macro-decorators';
import { action } from '@ember/object';
import { getStatusPageDomainSuffix } from 'freshservice/utils/status-page/create';
import { CUSTOM_DOMAIN_STATUS } from 'freshservice/constants/admin/status-page/customization/page-information';

/**
 * @param model -> object
 * @param form -> object
 * @param propertyName -> object
 * @param formScope -> object
 * @param schema -> object
 * @param fieldScopeMap -> object
 *
 * this is a render component of the ember dynamic form - renders the statusPage url radio field of customization
--}}
 */

export default class AdminStatusPageCustomizationCustomDomainComponent extends Component {
  customFieldOptions = {
    prefixValue: 'https://'
  }

  @tracked isCustomDomainValueChanged = false;
  @tracked customDomainStatus = CUSTOM_DOMAIN_STATUS.NOT_SET;

  @service currentAccount;
	@service flashMessages;
	@service intl;

  @alias('args.model') statusPageModel;

  constructor() {
    super(...arguments);
    this.defaultFieldOptions = {
      prefixValue: 'https://',
      suffixValue: getStatusPageDomainSuffix(this.currentAccount.full_domain)
    }

    if(this.statusPageModel.customDomain) {
      this.getCustomDomainStatus.perform();
    }
    this.statusPageModel.set('isCustomDomain', !!this.statusPageModel.customDomain);
  }

  get isGenerateBtnDisabled() {
    // we are disabling generate button if user inputs (adds/updates) custom domain value
      // or while making api call to generate cname
    return !(this.statusPageModel.customDomain && this.isCustomDomainValueChanged) || this.generateCName.lastPerformed?.isRunning;
  }

  get isCustomDomainStatusApiRunning() {
    return this.getCustomDomainStatus.lastPerformed?.isRunning;
  }

  get cNameKey() {
    return this.statusPageModel.get('settings.custom_domain_settings.cname_key');
  }

  get cNameValue() {
    return this.statusPageModel.get('settings.custom_domain_settings.cname_value');
  }

  get isCustomDomainVerified() {
    return this.statusPageModel.get('isCustomDomainVerified');
  }

  get isCustomDomainStatusVerified() {
    return this.customDomainStatus === CUSTOM_DOMAIN_STATUS.VERIFIED;
  }

  get isCustomDomainStatusPending() {
    return this.customDomainStatus === CUSTOM_DOMAIN_STATUS.PENDING;
  }

  get isCustomDomainStatusError() {
    return this.customDomainStatus === CUSTOM_DOMAIN_STATUS.CONFIGURATION_ERROR;
  }

  get formScope() {
    return { showErrorMessage : this.statusPageModel.get('showErrors')  };
  }

  @action
  updateCustomDomain(model, fieldName, value) {
    this.isCustomDomainValueChanged = true;
    model.set(fieldName, value);
  }

  @(task(function* () {
    yield this.statusPageModel.getCustomDomainStatus()
    .then((res) => {
      const { status } = res;
      if(status === 'active') {
        this.customDomainStatus = CUSTOM_DOMAIN_STATUS.VERIFIED;
      } else if (status === 'in_progress') {
        this.customDomainStatus = CUSTOM_DOMAIN_STATUS.PENDING;
      } else if (status === 'failed' || status === 'not_found') {
        this.customDomainStatus = CUSTOM_DOMAIN_STATUS.CONFIGURATION_ERROR;
        if(status === 'failed') {
          this.flashMessages.danger(this.intl.t(`fs.status_page.customization.status_page_url.cname.${status}`));
        }
      }
      this.isCustomDomainValueChanged = false;
    })
    .catch(() => {
      this.flashMessages.danger(this.intl.t('fs.status_page.customization.status_page_url.cname.failed'));
    });
	}).restartable())
	getCustomDomainStatus;

  @(task(function* () {
    let {
      validations
		} = this.statusPageModel;

    if(validations.get(`attrs.customDomain.isInvalid`)) {
      this.statusPageModel.set('showErrors', true);
    } else if(this.statusPageModel.changedAttributes()?.customDomain){
      this.customDomainStatus = CUSTOM_DOMAIN_STATUS.NOT_SET;
      yield this.statusPageModel
      .save({
        adapterOptions: {
          updateCustomDomain: true
        }
      })
      .then(() => {
        this.statusPageModel.set('isCustomDomainGenerated', true);
        this.getCustomDomainStatus.perform();
      })
      .catch(() => {
        this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
      });
    }
	}).restartable())
	generateCName;
}
