import DS from 'ember-data';
import window from 'ember-window-mock';
import ENV from 'freshservice/config/environment';
import ActiveModelAdapter from 'active-model-adapter';

import { computed } from '@ember/object';
import { isPresent } from '@ember/utils';
import { inject as service } from '@ember/service';
import { openUrl, jsonStringify } from 'freshservice/utils/common';

import { HTTP_STATUS_CODES } from 'freshservice/constants/http-status-codes';

const { InvalidError, errorsHashToArray } = DS;

export default class Application extends ActiveModelAdapter {
  @service intl;
  @service cookies;
  @service currentUser;
  @service flashMessages;
  @service currentAccount;
  @service reloadModels;

  @computed
  get host() {
    return (ENV.environment === 'development') ? `${ENV.APP.hostURL}/api/_` : '/api/_';
  }


  ajaxOptions(url, type, options) {
    let hash = super.ajaxOptions(url, type, options);
    if (type !== 'GET') {
      hash.headers = {
        ...(ENV.environment === 'development' ? (this.headers || {}) : {}),
        'X-CSRF-Token': this.currentAccount.getCsrfToken(),
        'Content-Type': 'application/json; charset=utf-8'
      };
      hash.body = jsonStringify(hash.data);
    }
    hash.mode = 'cors';
    hash.credentials = 'include';
    hash.timeout = 20000;
    return hash;
  }

  handleResponse(status, headers, payload) {
    let isAccountSuspended = isPresent(payload) && payload.code === 'account_suspended';

    this.reloadModels.handleDataVersionChanges(headers);

    // unauthenticated user
    if (status === HTTP_STATUS_CODES.Unauthorized) {
      return this.whenUnauthorized(payload);
    }
    // invalid payload
    else if (status === HTTP_STATUS_CODES.BadRequest && payload.errors) {
      return this.whenValidationFailsInServer(payload);
    }
    // rate limiting
    else if (status === HTTP_STATUS_CODES.TooManyRequests) {
      return this.whenTooManyRequests(payload);
    }
    // accepted response for delete request handled as error
    else if (status === HTTP_STATUS_CODES.Accepted && payload?.name === 'SyntaxError') {
      return new InvalidError([{accepted: true}]);
    }
    // redirect
    else if (status === HTTP_STATUS_CODES.Forbidden && payload?.redirect_location){
      return new InvalidError([{'status': status, 'redirectTo': payload.redirect_location}]);
    }
    // account suspended
    else if (
      (status === HTTP_STATUS_CODES.PaymentRequired && isAccountSuspended) || // handle AMS
      (status === HTTP_STATUS_CODES.Forbidden && isAccountSuspended) || // handle ember API endpoints
      isAccountSuspended // handle legacy API endpoints
    ) {
      return this.whenAccountIsSuspended();
    }
    // default
    else {
      return super.handleResponse(...arguments);
    }
  }

  whenUnauthorized() {
    this.cookies.write("return_to", window.location.pathname);
    openUrl('/logout');
  }

  whenValidationFailsInServer(payload) {
    // To-Do: isArray check shld be added like mentioned below in future.
    // let parseError = isArray(payload.errors) ? payload.errors : errorsHashToArray(payload.errors);
    let parseError = errorsHashToArray(payload.errors);

    return new InvalidError(parseError);
  }

  whenTooManyRequests(payload) {
    let errorCode = payload.code || 'too-many-requests';
    let rateLimitMessage;
    if (errorCode === 'outbound_limit_exceeded') {
      let { count, details } = payload.additional_info;
      rateLimitMessage = this.intl.t(`fs.errors.rate_limit.${errorCode}`, { count, details });
    } else {
      rateLimitMessage = this.intl.t(`fs.errors.rate_limit.${errorCode}`);
    }
    this.flashMessages.danger(rateLimitMessage);

    return new InvalidError([]);
  }

  whenAccountIsSuspended() {
    if (this.currentUser.hasAbility('manage_account')) {
      localStorage.setItem('showAdminSuspendedMessage', true);
      window.location.href = this.currentAccount.subscription.subscription_url;
    } else {
      this.whenUnauthorized();
    }
  }
}
