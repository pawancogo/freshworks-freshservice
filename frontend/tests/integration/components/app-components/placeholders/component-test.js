import { module, test } from 'qunit';
import { setupRenderingTest } from "ember-qunit";
import { hbs } from 'ember-cli-htmlbars';
import { setProperties } from '@ember/object';
import { render } from "@ember/test-helpers";
import { setupTranslations } from "freshservice/tests/lib/intl";
import placeholderPage from 'freshservice/tests/pages/components/app-components/placeholder-modal/placeholder';


async function renderComponent() {
  await render(hbs`
      <AppComponents::Placeholders  @modules = {{this.placeholderModules}}/>
  `)
}

const modules = ['alert', 'helpdesk'];
const unTranslatedKeys = {
    showLabel: 'fs.common.placeholder.nav_tabs.alert',
    hideLabel: 'fs.common.placeholder.nav_tabs.attachments',
    alertTabheading: 'fs.common.placeholder.nav_tabs.alert'
}

module('Integration | Component | app-components | placeholder', function(hooks) {
    setupRenderingTest(hooks);
    setupTranslations(hooks);

    hooks.beforeEach(async function() {
        setProperties(this, {
            placeholderModules: modules,
            showBtnLabel: unTranslatedKeys.showLabel,
            hideBtnLabel: unTranslatedKeys.hideLabel,
        });

    });

    test("it should render the placeholders component properly", async function(assert) {
      await render(hbs`
          <AppComponents::Placeholders
              @modules = {{this.placeholderModules}}
              @showBtnLabel={{this.showBtnLabel}}
              @hideBtnLabel={{this.hideBtnLabel}}/>
      `)

        assert.ok(placeholderPage.placeholderContainer, "Placeholder component rendered properly");
        assert.ok(placeholderPage.placeholderToggleBtn, "Insert/Hide Placeholder button rendered properly");
        assert.equal(placeholderPage.placeholderToggleBtnContent, this.intl.t(unTranslatedKeys.showLabel))
    })

    test('On opening Placeholders modal,Button text need to be change', async function(assert) {
        await render(hbs`
        <AppComponents::Placeholders
            @modules = {{this.placeholderModules}}
            @showBtnLabel={{this.showBtnLabel}}
            @hideBtnLabel={{this.hideBtnLabel}}/>
      `)

        await placeholderPage.clickPlaceholderToggleBtn();
        assert.equal(placeholderPage.placeholderToggleBtnContent, this.intl.t(unTranslatedKeys.hideLabel))
    })

    test('After opening the placeholder tab - check the placeholder nav tabs', async function(assert) {
        await renderComponent()

        await placeholderPage.clickPlaceholderToggleBtn();
        assert.equal(placeholderPage.placeholderTabsListCount, 2);
    })

    test('After opening the placeholder tab - check the placeholders', async function(assert) {
        await renderComponent()

        await placeholderPage.clickPlaceholderToggleBtn();
        assert.equal(placeholderPage.placeholderBtnListCount, 10);
    })

    test('On opening Placeholders, First tab content should be Primary Alert', async function(assert) {
        await renderComponent()

        await placeholderPage.clickPlaceholderToggleBtn();
        assert.ok(placeholderPage.isFirstPlaceholderTabPresent, "Primary Alert Tab is Present in Placeholder Modules Tab")
        assert.equal(placeholderPage.placeholderFirstBtnContent, this.intl.t(unTranslatedKeys.alertTabheading));
    })


    test('Modal should be closed on clicking modal close', async function(assert) {
        await renderComponent()

        await placeholderPage.clickPlaceholderToggleBtn();
        await placeholderPage.clickPlaceholderModalCloseBtn();
        assert.equal(placeholderPage.placeholderBtnListCount, 0);
    })
    test('tab navigation between placeholder modules should happen properly',async function(assert){
      await renderComponent()

      await placeholderPage.clickPlaceholderToggleBtn();
      await placeholderPage.clickPlaceholderSecondNavTabBtn();
      assert.equal(placeholderPage.placeholderBtnListCount, 1);
      await placeholderPage.clickPlaceholderFirstNavTabBtn();
      assert.equal(placeholderPage.placeholderBtnListCount, 10);
    })
});
