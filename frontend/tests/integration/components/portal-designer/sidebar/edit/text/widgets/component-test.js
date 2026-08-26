import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { render, click } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { set } from '@ember/object';
import sinon from 'sinon';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';

const PRIMARY_TRANSLATION = `Hi, how can we help you ?`;

const MOCK_TRANSLATIONS = {
  "en":{
    "portal":{
      "home_title":"How can we help you ?"
    }
  },
	"da":{
		"portal":{
			"home_title":"Hi in Danish"
		}
	}
};

const MOCK_SELECTION_DATA = { styleData: { marginTop: '0px' } };

const MOCK_ARGS = {
  type: 'selectSection',
	ceId: undefined
};



module('Integration | Component | portal-designer/sidebar/edit/text/widget', function(hooks) {
  setupRenderingTest(hooks);
  setupMirage(hooks);
	setupTranslations(hooks);
  setupSinonSandbox(hooks);

  hooks.beforeEach(function () {
    this.server.loadFixtures('languages');
    let translationService=this.owner.lookup('service:portal-designer-translations');
    set(translationService, 'primaryLanguage', {id:'en', value:'English'});
    set(translationService, 'translationsLangPath', "portal.home_title");
	set(translationService, 'customTranslations', MOCK_TRANSLATIONS);
    set(this, 'primaryTranslation', PRIMARY_TRANSLATION)
	set(this, "togglePlaceholderModal", function(){
		//do nothing
	})
	set(this, "selectionStyle", MOCK_SELECTION_DATA)
  })

  test('it renders', async function(assert) {
    const builder = this.owner.lookup('service:portal-builder');
    builder.selection.data = MOCK_SELECTION_DATA;
    const spySendToPortal = sinon.spy();
    builder.sendToPortal = spySendToPortal;
    await render(hbs`
      <div id="editor-component-label"></div>
      <PortalDesigner::Sidebar::Edit::Text::Widget
        @primaryTranslation = {{this.primaryTranslation}}
	      @togglePlaceholderModal = {{this.togglePlaceholderModal}}
	      @selectionStyle={{this.selectionStyle}}
      />`);

    assert.dom('.link-button').exists();
    assert.dom("#spacing-input-right").exists();
    assert.dom("#spacing-input-bottom").exists();
    assert.dom("#spacing-input-left").exists();
    assert.dom("#spacing-input-top").exists();
    await click('.link-button');
    assert.ok(spySendToPortal.withArgs(MOCK_ARGS).calledOnce,'send to portal called once with args');
  });
});
