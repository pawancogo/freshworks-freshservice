import Ember from 'ember';
import { typeOf } from '@ember/utils';

/**
 * Ember doesn't call the window.onerror for some of the errors and handles them by using
 * Ember.onerror. But, Sentry will listen to only window.onerror event to capture the errors.
 * 
 * So, overwriting the Ember.onerror to send error events to Sentry and also handle the default
 * behaviour. We are doing this in instance-initializers because some of the
 * plugins(ember-analytics-collector) are also overwritting Ember.onerror in instance-intializers
 * and we want our custom Ember.onerror to call last so that there wont be any effects by
 * the plugins
 * 
 * In Testing Env, we need to throw the error and it is mandatory. Check
 * https://github.com/emberjs/ember-qunit/pull/304 for more details
 */

export function initialize() {
  const {
    onerror: _originalOnError
  } = Ember;

  Ember.onerror = (error) => {
    if (window.FELogger) {
      window.FELogger.captureException(error);
    }
    if (window.Sentry && typeOf(window.Sentry.captureException) === 'function') {
      window.Sentry.captureException(error);
    }
    if (typeOf (_originalOnError) === 'function') {
      _originalOnError.call(Ember, error);
    }
    // eslint-disable-next-line 
    console.error(error);
    if (Ember.testing) {
      throw error;
    }
  };
}

export default {
  after: 'ember-data',
  initialize
};