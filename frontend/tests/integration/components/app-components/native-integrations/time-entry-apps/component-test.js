import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from "ember-cli-mirage/test-support";
import { quickbooksSelectors } from "freshservice/tests/pages/components/app-components/module-native-integrations/quickbooks"
import { harvestPage, harvestSelectors } from 'freshservice/tests/pages/components/app-components/module-native-integrations/harvest';
module('Integration | Component | app-components | native-integrations | time-entry-apps', function (hooks) {
    setupRenderingTest(hooks);
    setupMirage(hooks);

    hooks.beforeEach(async function () {
        this.store = this.owner.lookup('service:store');
        this.server.loadFixtures("tickets");
        this.server.loadFixtures('nativeIntegrations');
    });

    test('checkbox should be checked when it is found is in getIntegratedResourcesData and actiontype is add', async function (assert) {
        this.set('apps', ['freshbooks']);
        this.set('timeSheetModel', { id: 1 })
        this.set('model', { id: '1' })
        await render(hbs`<AppComponents::NativeIntegrations::TimeEntryApps
        @timeEntryModel={{this.timeSheetModel}} 
        @model={{this.model}}
        @actionType={{'add'}}
        @moduleId={{1}}
        @nativeApps={{this.apps}}/>`);
        assert.dom('.app-item').hasClass('selected');
        assert.dom('.native-app-item-content').hasClass('native-app-item-content');
    });

    test('checkbox should not be checked when it is found is in getIntegratedResourcesData and actiontype is edit for freshbooks', async function (assert) {
        this.set('apps', ['freshbooks']);
        this.set('timeSheetModel', { id: 1 })
        this.set('model', { id: '1' })
        await render(hbs`<AppComponents::NativeIntegrations::TimeEntryApps
        @timeEntryModel={{this.timeSheetModel}} 
        @model={{this.model}}
        @actionType={{'edit'}}
        @moduleId={{1}}
        @nativeApps={{this.apps}}/>`);
        assert.dom('.app-item').hasClass('app-item');
        assert.dom('.app-item').hasClass('hide');
    });

    test('checkbox should not be checked when it is found is in getIntegratedResourcesData and actiontype is edit for quickbooks', async function (assert) {
        this.set('apps', ['quickbooks']);
        this.set('timeSheetModel', { id: 1 })
        this.set('model', { id: '1' })
        await render(hbs`<AppComponents::NativeIntegrations::TimeEntryApps
        @timeEntryModel={{this.timeSheetModel}} 
        @model={{this.model}}
        @actionType={{'edit'}}
        @moduleId={{1}}
        @nativeApps={{this.apps}}/>`);
        assert.notOk(quickbooksSelectors.quickbooksEditPage.checked, "Checkbox is not checked for quickbooks");
    });

    test('checkbox should not be checked when it is found is in getIntegratedResourcesData and actiontype is edit for harvest', async function (assert) {
        this.set('apps', ['harvest']);
        this.set('timeSheetModel', { id: 1 })
        this.set('model', { id: '1' })
        await render(hbs`<AppComponents::NativeIntegrations::TimeEntryApps
        @timeEntryModel={{this.timeSheetModel}} 
        @model={{this.model}}
        @actionType={{'edit'}}
        @moduleId={{1}}
        @nativeApps={{this.apps}}/>`);
        assert.notOk(harvestSelectors.harvestEditPage.checked, "Checkbox is not checked for harvest");
    });

    test('Toggle the checkbox when actiontype is add for harvest', async function (assert) {
        this.set('apps', ['harvest']);
        this.set('timeSheetModel', { id: 1 })
        this.set('model', { id: '1' })
        await render(hbs`<AppComponents::NativeIntegrations::TimeEntryApps
        @timeEntryModel={{this.timeSheetModel}} 
        @model={{this.model}}
        @actionType={{'add'}}
        @moduleId={{1}}
        @nativeApps={{this.apps}}/>`);
        await harvestPage.harvestCheckbox();
        assert.notOk(harvestSelectors.harvestEditPage.checked, "Checkbox is not checked for harvest");
    });
})