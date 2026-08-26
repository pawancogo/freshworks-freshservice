import { module, test } from 'qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setProperties } from '@ember/object';
import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';

import { MODULE_CONFIG } from 'freshservice/constants/employees/onboarding/module-config';

async function renderComponent(){
  await render(hbs`<AppComponents::CommonListView
      @context = {{this.context}}
    />`);
}

module('Integration | Component | app-components | common-list-view', function (hooks) {
  setupRenderingTest(hooks);
  setupTranslations(hooks);

  test('Page title includes modulePluralCapitalized', async function (assert) {
    setProperties(this, {
      context: {
        onViewChange: () => {},
        moduleConfig: MODULE_CONFIG
      }
    })
    await renderComponent();
    assert.equal(document.title, this.intl.t(`fs.modules.${MODULE_CONFIG.modulePluralCapitalized}`));
  })

})

