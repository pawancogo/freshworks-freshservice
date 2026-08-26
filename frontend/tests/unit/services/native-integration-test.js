import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import Service from '@ember/service';

class MockCurrentAccount extends Service {
  getCsrfToken() {
    return 'headerToken';
  }
}

module('Unit | Service | native-integration', function(hooks) {
  setupTest(hooks);

  hooks.beforeEach(function () {
    this.service = this.owner.lookup('service:native-integration');
    this.owner.register('service:currentAccount', MockCurrentAccount);
  });

  hooks.after(function () {
    this.owner.destroy("service:native-integration");
    this.owner.destroy("service:currentAccount");
  });

  test('isAppInstalled should return false when app is not installed or appname is not passed', function(assert) {
    this.service.installedApps = undefined;
    const result = this.service.isAppInstalled();
    assert.false(result, 'Returns false when exception occurs in isAppInstalled');
  });

  test('it appendDefaultHeaders when header is not passed in param', function(assert) {
    const result = this.service.appendDefaultHeaders();
    assert.equal(result['X-CSRF-Token'], 'headerToken', 'Returns default header as mockData');
  });
});