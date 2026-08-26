import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { set } from '@ember/object';
import { click } from '@ember/test-helpers';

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
}

module('Integration | Component | portal-designer/sidebar/edit/text/settings', function(hooks) {
  setupRenderingTest(hooks);
  setupMirage(hooks);
	setupTranslations(hooks);

  hooks.beforeEach(function () {
    this.server.loadFixtures('languages');
    let translationService=this.owner.lookup('service:portal-designer-translations');
    set(translationService, 'primaryLanguage', {id:'en', value:'English'});
    set(translationService, 'translationsLangPath', "portal.home_title");
		set(translationService, 'customTranslations', MOCK_TRANSLATIONS);
    set(this, 'primaryTranslation', PRIMARY_TRANSLATION)
  })

  test('it renders', async function(assert) {

    await render(hbs`
    <PortalDesigner::Sidebar::Edit::Text::Settings
     @primaryTranslation = {{this.primaryTranslation}}
    />`);

    assert.equal(this.element.querySelector('[data-test-id="translation-text-primary"]').innerText.trim(), 'Hi, how can we help you ?', 'primary translation renders correctly');
		// assert.equal(this.element.querySelector('[data-test-id="secondary-translation-info"').innerText.trim(), "Secondary languages (1)", 'secondary translations count renders correctly'); //*This will be supported later
    await click('[data-test-id="add-translation-button"]'); //?for coverage
  });
});
