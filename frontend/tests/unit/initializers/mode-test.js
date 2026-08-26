import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';

module('Unit | Initializer | mode', function (hooks) {
    setupTest(hooks);

    // Below 2 tests will run in different containers with different ACCOUNT_ATTRIBUTES based on ACC_MODE, by filterring the tests based on "MSP_ENV:" string
    test('Account mode is ITSM', function (assert) {
        assert.equal(window.ACCOUNT_ATTRIBUTES.bootstrap.mode, 'itsm');
    });
    test('MSP_ENV: Account mode is MSP', function (assert) {
        assert.equal(window.ACCOUNT_ATTRIBUTES.bootstrap.mode, 'msp');
    });
});
