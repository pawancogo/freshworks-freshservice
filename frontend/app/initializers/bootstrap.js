import { Promise, all } from 'rsvp';
import ENV from 'freshservice/config/environment';
import Bootstrap from 'freshservice/temp-fixtures/bootstrap';
import User from 'freshservice/temp-fixtures/user';
import { handleAppInitError } from 'freshservice/utils/app-init';
import { registerDeprecationHandler } from '@ember/debug';

/*import { alias } from '@ember/object/computed';
import Freshservice from '../freshservice';
import { Promise, all } from 'rsvp';
import { handleAppInitError } from 'freshservice/utils/app-init';
import { mergeBootstrap } from 'freshservice/utils/bootstrap-client-store';

const localEnvironment = (ENV.environment == 'test') || (ENV.environment == 'development');

let determineProtocol = function(portal, account) {
  let { href, protocol, hostname } = window.location;
  if (protocol == 'http:' && portal.ssl_enabled) {
    window.location.replace(href.replace('http://', 'https://'));
  } else if (protocol == 'https:' && !portal.ssl_enabled && hostname != account.full_domain) {
    window.location.replace(href.replace('https://', 'http://'));
  }
};
*/
const bootstrapSuccess = (application) => {
  let errorCode = anyErrors();
  if (errorCode) {
    handleAppInitError(errorCode);
  } else {
    // let response = mergeBootstrap();
    // let { account, portal, agent } = response.bootstrap;

    window.ACCOUNT_ATTRIBUTES = window.__PREFETCHED.data.currentAccount;
    window.USER_ATTRIBUTES = window.__PREFETCHED.data.currentUser;

    application.advanceReadiness();
  }

};

const anyErrors = () => {
  // for testing
  let requestTypes = Object.keys(window.__PREFETCHED.xhr);
  for (let i = 0; i < requestTypes.length; i++) {
    let xhr = window.__PREFETCHED.xhr[requestTypes[i]];
    if (xhr.status != 200 && xhr.status != 304) {
      return xhr.status;
    }
  }
  return false;
};

const xhrPromise = (xhrName) => {
  return new Promise(function(resolve) {
    let xhr = window.__PREFETCHED.xhr[xhrName];
    if (xhr.readyState == 4) {
      resolve(xhr);
    } else {
      document.addEventListener(`prefetch_${xhrName}`, function() {
        resolve(xhr);
      });
    }

    xhr.onerror = function() {
      //for testing
      resolve(xhr);

      // reject({
      //   status: xhr.status,
      //   statusText: xhr.statusText
      // });
    };
  });
};

export function initialize(application) {
  if (ENV.APP.renderInEmber === true && ENV.environment == 'development') {
    application.deferReadiness();

    let requestTypes = Object.keys(window.__PREFETCHED.xhr);
    let allRequests = [];

    for (let i = 0; i < requestTypes.length; i++) {
      allRequests.push(xhrPromise(requestTypes[i]));
    }

    all(allRequests).then(bootstrapSuccess.bind(null, application));

    window.NProgress = { start: function() {},  done: function() {}}
  }

  if(ENV.environment === 'test' || ENV.environment === 'story') {
    window.ACCOUNT_ATTRIBUTES = Bootstrap;
    window.USER_ATTRIBUTES = User;

    window.NProgress = { start: function() {},  done: function() {}}
  }

  registerDeprecationHandler((message, options, next) => {
    // skip deprecations on non dev environments mainly to improve test rerun time
    if (ENV.environment === 'development') {
      next(message, options);
    }
  });
}

export default {
  name: 'bootstrap',
  initialize
};
