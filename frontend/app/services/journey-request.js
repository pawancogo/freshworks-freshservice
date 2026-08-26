import Service from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { JOURNEY_REQUEST_PRIVILEGES } from '../constants/module-journeys';
import { inject as service } from '@ember/service';
import { FEATURE_DOWNGRADE_CODE } from 'freshservice/constants/app-constants';
import { task, timeout } from 'ember-concurrency';
import { getEnvValue } from 'freshservice/utils/common';

const FEATURE_REDIRECT_TIMEOUT = getEnvValue({ prod: 3000, test: 100 });

export default class JourneyRequestService extends Service {

  @tracked canEditRequest = false;
  @tracked canDeleteRequest = false;
  @tracked canCancelRequest = false;
  @tracked canViewRequest = false;

  @service router;
  @service intl;
  @service flashMessages;

  initializePrivileges(privileges = []) {
    this.canViewRequest = privileges.includes(JOURNEY_REQUEST_PRIVILEGES.VIEW);
    this.canEditRequest = privileges.includes(JOURNEY_REQUEST_PRIVILEGES.EDIT);
    this.canCancelRequest = privileges.includes(JOURNEY_REQUEST_PRIVILEGES.CANCEL);
    this.canDeleteRequest = privileges.includes(JOURNEY_REQUEST_PRIVILEGES.DELETE);
  }

  resetPrivileges() {
    this.canViewRequest = false;
    this.canEditRequest = false;
    this.canCancelRequest = false;
    this.canDeleteRequest = false;
  }

  _checkIfFeatureIsRemoved(payload) {
    return payload.code === FEATURE_DOWNGRADE_CODE;
  }

  @(task(function* (payload, showFlashMessage = false) {
    if (this._checkIfFeatureIsRemoved(payload)) {
      const errorMessage = this.intl.t('fs.errors.require_feature', { feature: this.intl.t('fs.modules.journeys') });
      Object.assign(payload, { message: errorMessage });

      this.router.transitionTo('dashboard.index');
      this.flashMessages.clearMessages();
      if (showFlashMessage) {
        this.flashMessages.danger(errorMessage);
      }
      yield timeout(FEATURE_REDIRECT_TIMEOUT);
    }
  }).drop())
  redirectToDashboardIfFeatureIsRemoved;
}
