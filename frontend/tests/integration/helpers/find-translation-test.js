import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';

const CUSTOM_TRANSLATIONS_STUB={
  "en":{
    "portal":{
      "home_title": "How can we help you ?"
    }
  }
}
module('Integration | Helper | find-translation', function(hooks) {
  setupRenderingTest(hooks);

  // Replace this with your real tests.
  test('it finds respective custom translation', async function(assert) {
    this.set('path', 'portal.home_title');
    this.set('locale', 'en');
    this.set('customTranslations', CUSTOM_TRANSLATIONS_STUB);

    await render(hbs`{{find-translation this.path this.locale translations=this.customTranslations}}`);

    assert.equal(this.element.textContent.trim(), 'How can we help you ?');

    this.set('locale', 'fr');

    await render(hbs`{{find-translation this.path this.locale translations=this.customTranslations}}`);

    assert.equal(this.element.textContent.trim(), '');

  });
});
