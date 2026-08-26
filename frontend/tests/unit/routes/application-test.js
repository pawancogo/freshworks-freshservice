import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from 'ember-cli-mirage/test-support';
import sinon from 'sinon';

const translationsData = {
  key1: {
    key2: {
      key3: 'ITSM value'
    }
  },
  overrides: {
    msp: {
      key1: {
        key2: {
          key3: 'MSP value'
        }
      }
    },
    itsm: {
      esm: {
        key1: {
          key2: {
            key3: 'ESM value'
          }
        }
      }
    }
  }
};

module('Unit | Route | application', function (hooks) {
  setupTest(hooks);
  setupTranslations(hooks);
  setupMirage(hooks);

  hooks.beforeEach(function () {
    this.server.get('/a/translations/en.json', () => translationsData, 200)
    this.intl.setLocale('en');
  });

  test('it exists', function (assert) {
    let route = this.owner.lookup('route:application');
    assert.ok(route);
  });

  test("i18n override: ITSM value", async function (assert) {

    // Arrange: Get the route instance
    let route = this.owner.lookup('route:application');

    // Call _loadTranslations to load translations
    await route._loadTranslations('en');

    // Arrange
    const value = this.intl.t("key1.key2.key3");

    // Assert
    assert.equal(value, "ITSM value");
  });

  test("i18n override: MSP value", async function (assert) {

    // Arrange: Get the route instance
    let route = this.owner.lookup('route:application');
    let backup = route.currentAccount.accountData.mode;
    route.currentAccount.accountData.mode = 'msp';

    // Call _loadTranslations to load translations
    await route._loadTranslations('en');
    // Arrange
    const value = this.intl.t("key1.key2.key3");

    // Assert
    assert.equal(value, "MSP value");

    // Reset the mode value
    route.currentAccount.accountData.mode = backup;
  });

  test("i18n cloud type override: ESM value", async function (assert) {
    // Arrange: Get the route instance
    let route = this.owner.lookup('route:application');
    let backup = route.currentAccount.accountData.mode;
    let backupCloudType = route.currentAccount.accountData.cloud_type;
    route.currentAccount.accountData.mode = 'itsm';
    route.currentAccount.accountData.cloud_type = { name: 'ESM' };

    // Call _loadTranslations to load translations
    await route._loadTranslations('en');
    // Arrange
    const value = this.intl.t("key1.key2.key3");

    // Assert
    assert.equal(value, "ESM value");

    // Reset the mode value
    route.currentAccount.accountData.mode = backup;
    route.currentAccount.accountData.cloud_type = backupCloudType;
  });

  test("UserPilot reload: should call userpilot.reload() when userpilot exists", function (assert) {
    // Arrange: Mock window.userpilot
    const mockUserPilot = {
      reload: function() {}
    };
    window.userpilot = mockUserPilot;

    // Spy on the reload method
    const reloadSpy = sinon.spy(mockUserPilot, 'reload');

    // Act: Get the route instance (constructor will set up the event listener)
    let route = this.owner.lookup('route:application');

    // Simulate routeDidChange event
    route.router.trigger('routeDidChange');

    // Assert
    assert.ok(reloadSpy.calledOnce, 'userpilot.reload() should be called once');

    // Cleanup
    reloadSpy.restore();
    delete window.userpilot;
  });

  test("UserPilot reload: should not call userpilot.reload() when userpilot does not exist", function (assert) {
    // Arrange: Ensure window.userpilot is undefined
    delete window.userpilot;

    // Act: Get the route instance (constructor will set up the event listener)
    let route = this.owner.lookup('route:application');

    // Simulate routeDidChange event
    route.router.trigger('routeDidChange');

    // Assert: Test passes if no error is thrown when userpilot is undefined
    assert.ok(true, 'should handle missing userpilot gracefully');
  });

  test("UserPilot reload: should handle multiple route changes", function (assert) {
    // Arrange: Mock window.userpilot
    const mockUserPilot = {
      reload: function() {}
    };
    window.userpilot = mockUserPilot;

    // Spy on the reload method
    const reloadSpy = sinon.spy(mockUserPilot, 'reload');

    // Act: Get the route instance (constructor will set up the event listener)
    let route = this.owner.lookup('route:application');

    // Simulate multiple routeDidChange events
    route.router.trigger('routeDidChange');
    route.router.trigger('routeDidChange');
    route.router.trigger('routeDidChange');

    // Assert
    assert.equal(reloadSpy.callCount, 3, 'userpilot.reload() should be called for each route change');

    // Cleanup
    reloadSpy.restore();
    delete window.userpilot;
  });
});
