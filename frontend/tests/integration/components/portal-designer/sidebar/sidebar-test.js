import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import Service from '@ember/service';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import PORTAL_VERSION from 'freshservice/mirage/fixtures/portal-version';


const MOCK_TRANSLATIONS = {
  "en":{
    "portal":{
      "home_title":"How can we help you ?"
    }
  }
}

const BUILDER_SERVICE_STUB = Service.extend({
  translations: MOCK_TRANSLATIONS
})

module('Integration | Component | portal-designer/sidebar', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(function () {
		this.store = this.owner.lookup('service:store');
	});
	hooks.afterEach(function () {
		this.store.unloadAll('portal_version');
	});

  test('it renders sidebar with loader container', async function(assert) {
    this.owner.register('service:portal-builder',BUILDER_SERVICE_STUB);
	  this.set('model', this.store.createRecord('portal_version', PORTAL_VERSION))
    await render(hbs`<PortalDesigner::Sidebar @model={{this.model}} @page={{'home-page-designer'}}/>`);
    assert.dom('.loader-container').exists();
  });

  test('it renders sidebar with contents', async function(assert) {
    this.owner.register('service:portal-builder',BUILDER_SERVICE_STUB);
	  this.set('model', this.store.createRecord('portal_version', PORTAL_VERSION))
    await render(hbs`<PortalDesigner::Sidebar @model={{this.model}} @page={{'colors-and-fonts'}}/>`);
    assert.dom('.loader-container').doesNotExist();
    assert.dom('#editor-component-label').exists();
    assert.dom('#editor-component-label h2').hasText(this.intl.t("portal_designer.colors_and_fonts"));
    assert.dom('#editor-component-label p').hasText(this.intl.t("portal_designer.apply_to_entire_portal"));
  });
});
