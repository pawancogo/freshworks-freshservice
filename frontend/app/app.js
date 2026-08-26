import Application from '@ember/application';
import Resolver from 'ember-resolver';
import loadInitializers from 'ember-load-initializers';
import config from 'freshservice/config/environment';
import MspResolver from './resolver';

const isMSPEnabled = window?.ACCOUNT_ATTRIBUTES?.bootstrap?.mode === 'msp';

export default class App extends Application {
  modulePrefix = config.modulePrefix;
  podModulePrefix = config.podModulePrefix;
  // if msp mode is enabled, use MspResolver to resolve models/adapters/serializers etc from msp folder.
  Resolver = isMSPEnabled ? MspResolver : Resolver;
}

loadInitializers(App, config.modulePrefix);
