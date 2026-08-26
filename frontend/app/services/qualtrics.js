import Service, { inject as service } from '@ember/service';
import {
  PRODUCT_DISPLAY_NAME_ITSM,
  PRODUCT_DISPLAY_NAME_MSP,
  PRODUCT_DISPLAY_NAME_ESM
} from 'freshservice/constants/app-constants';
import injectScripts from 'freshservice/utils/inject-scripts';
import { SCRIPTS } from 'freshservice/constants/injected-scripts';

/**
 * Qualtrics Service
 *
 * Documentation:
 * https://confluence.freshworks.com/spaces/FRES/pages/576199622/Qualtrics+-+Implementation
 */

/**
 * Privilege constants
 */
const PRIVILEGES = {
  AGENT: 'Agent',
  ACCOUNT_ADMIN: 'Account Admin',
  ADMIN: 'Admin'
};

export default class QualtricsService extends Service {
  @service currentAccount;
  @service currentUser;

  /**
   * Prevent multiple initializations across route transitions
   */
  qualtricsInitialized = false;

  /**
   * Determine user privilege for Qualtrics
   */
  getPrivilege(user, roleNames = []) {
    const hasAccountAdminRole = roleNames.some(
      role => role?.toLowerCase().includes(PRIVILEGES.ACCOUNT_ADMIN.toLowerCase())
    );

    if (hasAccountAdminRole) {
      return PRIVILEGES.ACCOUNT_ADMIN;
    }

    if (user.isPlayGod) {
      return PRIVILEGES.ADMIN;
    }

    return PRIVILEGES.AGENT;
  }

  show() {
    if (this.qualtricsInitialized) {
      return;
    }

    const account = this.currentAccount;
    const user = this.currentUser;

    if (!account?.id || !user) {
      return;
    }

    if (!user.showNPSSurvey) {
      return;
    }

    const qualtricsConfig = account.accountData?.qualtrics;
    if (!qualtricsConfig?.script_url || !qualtricsConfig?.qualtrics_container_id) {
      return;
    }

    this.qualtricsInitialized = true;

    const {
      script_url: scriptUrl,
      qualtrics_container_id: qualtricsContainerId
    } = qualtricsConfig;

    const roleNames = user.userRoles || [];
    const privilege = this.getPrivilege(user, roleNames);
    const roleName = roleNames.join(', ');

    const productDisplayName = account.msp
      ? PRODUCT_DISPLAY_NAME_MSP
      : (account.isEsmCloudType ? PRODUCT_DISPLAY_NAME_ESM : PRODUCT_DISPLAY_NAME_ITSM);

    window.QSI = window.QSI || {};
    window.QSI.config = {
      externalReference: `${productDisplayName} - ${account.id}`,
      workEmail: user.userEmail,
      userCreatedDate: user.userCreatedAt,
      firstName: user.userFirstname,
      lastName: user.userLastname,
      privilege,
      roleName,
      product: productDisplayName,
      accountId: account.id,
      subscriptionPlan: account.subscription?.subscription_plan,
      accountStatus: account.subscription?.state,
      language: user.language || 'en'
    };

    if (!document.getElementById(qualtricsContainerId)) {
      const div = document.createElement('div');
      div.id = qualtricsContainerId;
      document.body.appendChild(div);
    }

    injectScripts({ src: scriptUrl, id: SCRIPTS.qualtricsjs })
      .then(async () => {
        await this.waitUntil(
          () => !!window.QSI?.API?.load,
          { errorMessage: 'Qualtrics stub not available' }
        );

        window.QSI.API.load();

        await this.waitUntil(
          () => !!window.QSI?.API?.run && !!window.QSI?.API?.Events,
          { errorMessage: 'Qualtrics runtime not ready' }
        );

        if (!window.QSI?.API?.run) {
          throw new Error('Qualtrics API.run not available after initialization');
        }

        window.QSI.API.run();
      })
      .catch(() => {
        this.qualtricsInitialized = false; // allow retry on failure
      });
  }

  /**
   * Generic async polling helper to wait until a condition is met
   */
  async waitUntil(
    check,
    {
      timeoutMs = 10000,
      intervalMs = 50,
      errorMessage = 'Condition not met'
    } = {}
  ) {
    const start = Date.now();

    while (Date.now() - start < timeoutMs) {
      if (check()) {
        return;
      }

      await new Promise(resolve => setTimeout(resolve, intervalMs));
    }

    throw new Error(errorMessage);
  }
}