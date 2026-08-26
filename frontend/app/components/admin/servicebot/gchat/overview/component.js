import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import {
  GCHAT_INSTALL_PLAN_CUMULATIVE_FEATURE_MAPPING,
  GCHAT_INSTALL_PLAN_DISTINCT_FEATURE_MAPPING,
  GCHAT_MODULE_PREFIX
} from 'freshservice/constants/admin/servicebot/gchat';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';
import { PLAN_ORDER_ARR } from 'freshservice/constants/admin/servicebot/common';

export default class GchatOverviewComponent extends Component {
  appConstants = {
    planCumulativeFeatureMapping: GCHAT_INSTALL_PLAN_CUMULATIVE_FEATURE_MAPPING,
    planDistinctFeatureMapping: GCHAT_INSTALL_PLAN_DISTINCT_FEATURE_MAPPING,
    modulePrefix: GCHAT_MODULE_PREFIX
  }

  @extendForMSP(EXTENSION_TYPE.PARENT)
  get appPlanOrder() {
    return PLAN_ORDER_ARR;
  }

  @service currentAccount;
  @service intl;

  get isMspMode() {
    return !this.args.model?.virtual_agent_with_esm && this.currentAccount.hasFeature('msp_plugin');
  }

  get mspNote () {
    return this.isMspMode ? `<li class='info-list-item'>${this.intl.t('fs.gchat.msp_note')}</li>`: '';
  }
}

