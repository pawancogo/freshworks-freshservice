import Application from 'freshservice/app';
import config from 'freshservice/config/environment';
import * as QUnit from 'qunit';
import { setApplication } from '@ember/test-helpers';
import { setup } from 'qunit-dom';
import start from 'ember-exam/test-support/start';
import { setupGlobalA11yHooks } from 'ember-a11y-testing/test-support';
import registerWaiter from 'ember-raf-scheduler/test-support/register-waiter';
import './helpers/flash-message';
import { setupDynamicImports } from './lib/test-helpers/setup-dynamic-imports';
import Resolver from 'ember-resolver';
import MspResolver from 'freshservice/resolver';

QUnit.config.failOnZeroTests = false;

setup(QUnit.assert);
const isMspMode = config.bootstrapAccMode === 'msp';
let ResolverClass = isMspMode ? MspResolver : Resolver;

setApplication(Application.create({...config.APP, ...{ Resolver: ResolverClass }}));

/*
		Note:
			The reason for loading dynamic imports before running tests instead of getting them loaded
			from test cases, is because of an open issue of the ember-auto-import
			(https://github.com/ef4/ember-auto-import/issues/133). The temporary
			solution provided in the above issue also doesn't work inside ember
			addons consistently.
	*/
if (config.preloadDynamicImportsForTests) {
	QUnit.begin(async () => {
		await setupDynamicImports();
	});
}

setupGlobalA11yHooks(() => true);
registerWaiter();

start({
	setupEmberOnerrorValidation: true,
	setupTestIsolationValidation: true
});
