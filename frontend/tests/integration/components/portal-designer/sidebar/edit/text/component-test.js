import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { render, click } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { set } from '@ember/object';
import Service from '@ember/service';
import sinon from 'sinon';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';

const PRIMARY_TRANSLATION = `<p>Hi, how can.&nbsp; we help you?</p>`;
const LANG_PATH = "portal.home_title";
const MOCK_TRANSLATIONS = {
  "en":{
    "portal":{
      "home_title":"How can we help you ?"
    }
  }
};

const MOCK_ARGS = {
  type: 'selectSection',
	ceId: undefined
};

const BUILDER_SERVICE_STUB = Service.extend({
  translations: MOCK_TRANSLATIONS
})
module('Integration | Component | portal-designer/sidebar/edit/text', function(hooks) {
  setupRenderingTest(hooks);
  setupMirage(hooks);
	setupTranslations(hooks);
  setupSinonSandbox(hooks);

  hooks.beforeEach(function () {
    this.server.loadFixtures('languages');
    this.owner.register('service:portal-builder', BUILDER_SERVICE_STUB);
    let translationService=this.owner.lookup('service:portal-designer-translations');
		translationService.initTextTranslations(LANG_PATH)
    let store = this.owner.lookup('service:store');
    set(this, 'portalDesignerTranslations', translationService);
    set(this, 'store', store);
    set(this, 'primaryTranslation', PRIMARY_TRANSLATION)
    set(this, "togglePlaceholderModal", function(){
      //do nothing
    })
  })

  test('it renders text-settings', async function(assert) {

    await render(hbs`
		<div id="editor-component-label"></div>
    <PortalDesigner::Sidebar::Edit::Text
      @primaryTranslation = {{this.primaryTranslation}}
    />`);
    assert.ok(true);
  });

  test('it fetches language', async function(assert){
    await render(hbs`
		<div id="editor-component-label"></div>
    <PortalDesigner::Sidebar::Edit::Text
      @primaryTranslation = {{this.primaryTranslation}}
    />`);

    assert.deepEqual(this.portalDesignerTranslations.primaryLanguage, {
			"id": "en",
			"primary": true,
			"value": "English"
		}, 'Primary language is updated');

		assert.equal(this.portalDesignerTranslations.supportedLanguages.length, 3, 'secondary languages fetched');
  })

  test('it renders component and triggers click', async function(assert) {
    const builder = this.owner.lookup('service:portal-builder');

    const spySendToPortal = sinon.spy();
    builder.sendToPortal = spySendToPortal;

    await render(hbs`
      <div id="editor-component-label"></div>
      <PortalDesigner::Sidebar::Edit::Text
        @primaryTranslation = {{this.primaryTranslation}}
	      @togglePlaceholderModal = {{this.togglePlaceholderModal}}
      />`);

    assert.dom('.link-button').exists();
    await click('.link-button');
    assert.ok(spySendToPortal.withArgs(MOCK_ARGS).calledOnce,'send to portal called once with args');

  });

});
