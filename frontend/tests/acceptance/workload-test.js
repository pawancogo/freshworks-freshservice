import Service from '@ember/service';
import ENV from 'freshservice/config/environment';

import { resolve } from 'rsvp';
import { task, timeout } from 'ember-concurrency';
import { module, test } from 'qunit';
import { visit, currentURL } from '@ember/test-helpers';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupApplicationTest } from 'ember-qunit';
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
class MockService1 extends Service {
  changeFormFieldHash = Object.freeze({
    status: {
      choices: [
        { id: 1, value: 'Open' },
        { id: 2, value: 'Planning' },
        { id: 3, value: 'Awaiting Approval' },
        { id: 4, value: 'Pending Release' },
        { id: 5, value: 'Pending Review' },
        { id: 6, value: 'Closed' }
      ]
    }
  });

	setModuleFormFieldsMeta(moduleName, meta) {
		this[`${moduleName}FormFieldsMeta`] = meta || {};
	}

  @task(function* () {
    yield timeout(50);
  }).restartable() fetchModuleFields;
}

const ENTERPRISE_PLAN = {
  features: ['itil_modules', 'workload_management'],
  subscription: {
    subscription_plan: "Enterprise"
  }
}

const MOCK_FETCH_SERVICE = Service.extend({
  request(path, options) {
    let response = null;
    this.setProperties({
      path,
      options
    });
    if (path === 'workload/settings') {
      response = {
        'enabled': true,
        'workload_settings': {
          'allocation_levels': {
            'low_workload': {
              'inclusive': false,
              'percentage': 80
            },
            'high_workload': {
              'inclusive': true,
              'percentage': 100
            }
          }
        }
      }
    }
    return resolve(response);
  },
  json() {
    return [];
  },
  host: (ENV.environment === 'development') ? `${ENV.APP.hostURL}/api/_/` : '/api/_/'
})


module('Acceptance | workload', function (hooks) {
  setupApplicationTest(hooks);
	setupMirage(hooks);

  test('visiting /workload should load the route if wlm feature is enabled', async function (assert) {
    this.owner.register('service:fetch', MOCK_FETCH_SERVICE);
    this.workloadService = this.owner.lookup("service:workload");
    this.owner.register('service:moduleFields', MockService1);
    stubCurrentUser({
      isPlayGod: true,
      privileges: ['manage_tickets', 'view_problems', 'view_changes', 'view_releases', 'view_projects']
    })
    stubCurrentAccount(ENTERPRISE_PLAN);
    await visit('/workload');
    assert.true(currentURL().includes('/workload'));
    this.owner.destroy("service:current-account");
  });

  test('visiting /workload should abort the transition if workload_management features is not enabled', async function (assert) {
    assert.expect(1);
    stubCurrentAccount({
      temp_features: ["demo_features"],
    });
    try {
      await visit('/workload');
    } catch (e) {
      assert.equal(e.message, 'TransitionAborted');
    }
  });
});
