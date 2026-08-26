import { module, test } from 'qunit';
import { getPortalFieldChecks } from 'freshservice/utils/clients/common';
import { setupTest } from 'ember-qunit';
import { setupTranslations } from "freshservice/tests/lib/intl";
import { CLIENT_STATES } from 'freshservice/constants/clients/common';

module('Unit | Utils | Modules | Clients | Portal Field Check', function(hooks) {
    setupTest(hooks);
    setupTranslations(hooks);

    test('if no portal was previously selected and a new portal is selected, it should return an info message', async function(assert) {
        const oldValue = null;
        const value = {
            name: 'test'
        };
        const client = { state: CLIENT_STATES.active };
        const { type, messages, iconClass } = getPortalFieldChecks(oldValue, value, client, this.intl);
        assert.equal(type, 'info', 'type should be info');
        assert.deepEqual(messages, [this.intl.t('fs.clients.map_support_portal.info_message', {
            domain: value.name
        })], 'message should be fs.clients.map_support_portal.info_message');
        assert.equal(iconClass, 'fill-color-semantic', 'iconClass should be fill-color-semantic');
    });

    test('if a default portal was previously selected and no portal is selected now, it should return an alert and warning message', async function (assert) {
        const oldValue = {
            name: 'test',
            workspacesCount: 2,
            mainPortal: true
        };
        const value = null;
        const client = { state: CLIENT_STATES.active };
        const { type, messages, iconClass } = getPortalFieldChecks(oldValue, value, client, this.intl);
        assert.equal(type, 'warning', 'type should be warning');
        assert.deepEqual(messages, [this.intl.t('fs.clients.map_support_portal.warning_message', {
            domain: oldValue.name
        })], 'message should be support portal warning message');
        assert.equal(iconClass, 'fill-color-semantic-warning', 'iconClass should be fill-color-semantic-warning');
    });

    test('if a default portal was previously selected and a new portal is selected, it should return an alert message for the change', async function (assert) {
        const oldValue = {
            name: 'test',
            workspacesCount: 2,
            mainPortal: true
        };
        const value = {
            name: 'test1'
        };
        const client = { state: CLIENT_STATES.active };
        const { type, messages, iconClass } = getPortalFieldChecks(oldValue, value, client, this.intl);
        assert.equal(type, 'warning', 'type should be warning');
        assert.deepEqual(messages, [this.intl.t('fs.clients.map_support_portal.alert_message2', {
            domain: oldValue.name,
            new_domain: value.name
        })], 'message should be alert message 2');
        assert.equal(iconClass, 'fill-color-semantic-warning', 'iconClass should be fill-color-semantic-warning');
    });

    test('if a non-default portal was previously selected and no portal is selected now, it should return a warning message', async function (assert) {
        const oldValue = {
            name: 'test',
            workspacesCount: 2,
            mainPortal: false
        };
        const value = null;
        const client = { state: CLIENT_STATES.active };
        const { type, messages, iconClass } = getPortalFieldChecks(oldValue, value, client, this.intl);
        assert.equal(type, 'warning', 'type should be warning');
        assert.deepEqual(messages, [this.intl.t('fs.clients.map_support_portal.warning_message', {
            domain: oldValue.name
        })], 'message should be fs.clients.map_support_portal.warning_message');
        assert.equal(iconClass, 'fill-color-semantic-warning', 'iconClass should be fill-color-semantic-warning');
    });

    test('if a non-default portal was previously selected and a new portal is selected, it should return a warning message for the change', async function (assert) {
        const oldValue = {
            name: 'test',
            workspacesCount: 2
        };
        const value = {
            name: 'test1'
        };
        const client = { state: CLIENT_STATES.active };
        const { type, messages, iconClass } = getPortalFieldChecks(oldValue, value, client, this.intl);
        assert.equal(type, 'warning', 'type should be warning');
        assert.deepEqual(messages, [this.intl.t('fs.clients.map_support_portal.alert_message2', {
            domain: oldValue.name,
            new_domain: value.name
        })], 'message should be fs.clients.map_support_portal.alert_message2');
        assert.equal(iconClass, 'fill-color-semantic-warning', 'iconClass should be fill-color-semantic-warning');
    });

    test('if the client is not active, no messages should be returned', async function(assert) {
        const oldValue = null;
        const value = {
            name: 'test'
        };
        const client = { state: CLIENT_STATES.inactive };
        const { type, messages, iconClass } = getPortalFieldChecks(oldValue, value, client, this.intl);
        assert.equal(type, null, 'type should be null');
        assert.deepEqual(messages, [], 'messages should be an empty array');
        assert.equal(iconClass, null, 'iconClass should be null');
    });

    test('if the old portal is null and the client is inactive, no messages should be returned', async function(assert) {
        const oldValue = null;
        const value = {
            name: 'test'
        };
        const client = { state: CLIENT_STATES.inactive };
        const { type, messages, iconClass } = getPortalFieldChecks(oldValue, value, client, this.intl);
        assert.equal(type, null, 'type should be null');
        assert.deepEqual(messages, [], 'messages should be an empty array');
        assert.equal(iconClass, null, 'iconClass should be null');
    });

    test('if the old portal is dedicated but not default, and the client is inactive, no messages should be returned', async function(assert) {
        const oldValue = {
            name: 'test',
            workspacesCount: 1,
            mainPortal: false
        };
        const value = null;
        const client = { state: CLIENT_STATES.inactive };
        const { type, messages, iconClass } = getPortalFieldChecks(oldValue, value, client, this.intl);
        assert.equal(type, 'error', 'type should be error');
        assert.deepEqual(messages, [
            this.intl.t('fs.clients.map_support_portal.alert_message1', {
                domain: oldValue.name
            })
        ], 'messages should be alert_message1');
        assert.equal(iconClass, 'fill-col-danger', 'iconClass should be fill-col-danger');
    });
});