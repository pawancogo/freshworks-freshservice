import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';
import { setProperties } from '@ember/object';

import { triggerKeyDown } from 'ember-keyboard';
import { selectChoose } from 'ember-power-select/test-support';

import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';

import sinon from 'sinon';
import Response from 'ember-cli-mirage/response';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import Watchers from 'freshservice/tests/pages/components/module-tickets/quick-actions-watchers';

module('Integration | Component | module-tickets/details/quick-actions/watchers', function (hooks) {
    setupRenderingTest(hooks);
    setupSinonSandbox(hooks);
    setupMirage(hooks);
    setupTranslations(hooks);

    hooks.beforeEach(async function () {
        stubCurrentUser({ preferences: { shortcuts_enabled: true } });
        this.store = this.owner.lookup('service:store');
        this.agentsGroups = this.owner.lookup('service:agentsGroups');

        this.server.loadFixtures('tickets');
        this.server.loadFixtures('problems');
        this.server.loadFixtures('users');
    });

    async function renderComponent() {
        await render(hbs`<UiComponents::CommonModule::QuickActions::Watchers @model={{this.model}} @module={{this.module}} />`);
    }

    async function getComponentProps(store, config = {}) {
        return {
            model: await store.findRecord('ticket', 17),
            module: 'ticket',
            ...config
        }
    }

    test('Should render quick actions watcher and toggle watcher button', async function (assert) {
        setProperties(this, await getComponentProps(this.store));
        await renderComponent();

        assert.ok(Watchers.quickActionsWatcherWrapperExists, 'Quick actions wrapper exists');
        assert.ok(Watchers.watcherDropdownExists, 'Watcher Dropdown Exists');
        await Watchers.openWatcherDropdown();
        assert.ok(Watchers.watchersContainerOpened)
    });

    test('Should click on Add me option and add current user as a watcher', async function (assert) {
        setProperties(this, await getComponentProps(this.store));
        await renderComponent();

        assert.ok(Watchers.quickActionsWatcherWrapperExists, 'Quick actions wrapper exists');
        await Watchers.openWatcherDropdown();
        // if there is no watchers then only click on Add me button
        assert.equal(Watchers.noWatchersExistenceText, this.intl.t('fs.common.modules.quick_actions.watchers.no_watchers'));
        await Watchers.clickOnAddMe();
        // current user watcher added
        assert.ok(Watchers.watchersListExists, 'Watcher added');
    });

    test('Should unwatch the watcher from watchers list', async function (assert) {
        setProperties(this, await getComponentProps(this.store));
        await renderComponent();

        assert.ok(Watchers.quickActionsWatcherWrapperExists, 'Quick actions wrapper exists');
        await Watchers.openWatcherDropdown();
        // if there is no watchers then only click on Add me button
        assert.equal(Watchers.noWatchersExistenceText, this.intl.t('fs.common.modules.quick_actions.watchers.no_watchers'));
        await Watchers.clickOnAddMe();
        // current user watcher added
        assert.ok(Watchers.watchersListExists, 'Watcher added');
        await Watchers.unwatchWatchers();
        assert.equal(Watchers.noWatchersExistenceText, this.intl.t('fs.common.modules.quick_actions.watchers.no_watchers'));
    });

    test('Should unwatch the watcher from watchers list for problem module', async function (assert) {
        setProperties(this, await getComponentProps(this.store, {
            model: await this.store.findRecord('problem', 1),
            module: 'problem' 
        }));
        await renderComponent();

        await Watchers.openWatcherDropdown();
        await Watchers.clickOnAddMe();
        await Watchers.unwatchWatchers();
        assert.equal(Watchers.noWatchersExistenceText, this.intl.t('fs.common.modules.quick_actions.watchers.no_watchers'));
    });

    test('Should toggle the add watchers input and render agents', async function (assert) {
        setProperties(this, await getComponentProps(this.store));
        await renderComponent();

        assert.ok(Watchers.quickActionsWatcherWrapperExists, 'Quick actions wrapper exists');
        await Watchers.openWatcherDropdown();
        // if there is no watchers then only click on Add me button
        assert.ok(Watchers.addWatchersInputExists, 'Add watchers input exists');
        await selectChoose('.search-agents', '.ember-power-select-option', '0');
        await selectChoose('.search-agents', '.ember-power-select-option', '2');
        assert.equal(Watchers.watchers, 2);
    });

    test('Should throw error when trying to remove from watchers list', async function (assert) {
        this.server.put('/api/_/tickets/:id/unwatch', () => {
          return new Response(500, {}, {});
        });

        let dangerFlash = spyFlashMessage('danger');

        setProperties(this, await getComponentProps(this.store));
        await renderComponent();

        await Watchers.openWatcherDropdown();
        await Watchers.clickOnAddMe();
        await Watchers.unwatchWatchers();

        assert.ok(dangerFlash.calledOnce);
    });

    test('Should throw error when trying to add me as watcher', async function (assert) {
        this.server.post('/api/_/tickets/:id/watch', () => {
          return new Response(500, {}, {});
        });

        let dangerFlash = spyFlashMessage('danger');

        setProperties(this, await getComponentProps(this.store));
        await renderComponent();

        await Watchers.openWatcherDropdown();
        await Watchers.clickOnAddMe();
        assert.ok(dangerFlash.calledOnce);
    });

    test('Should trigger shortcut for watching and unwatching', async function (assert) {
        let spy = sinon.spy();
        let TicketDetailsShortcut = this.owner.factoryFor('service:keyboard-shortcuts.ticket-details');
        TicketDetailsShortcut = TicketDetailsShortcut.create();
        TicketDetailsShortcut.context = { toggleWatcher: spy };

        setProperties(this, await getComponentProps(this.store));
        await renderComponent();

        await triggerKeyDown('w');
        await triggerKeyDown('w');
        assert.ok(spy.calledTwice);
    });
});
