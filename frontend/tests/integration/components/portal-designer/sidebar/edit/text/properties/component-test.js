import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, click } from '@ember/test-helpers';
import hbs from 'htmlbars-inline-precompile';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import Service from '@ember/service';



const MOCK_TRANSLATIONS = {
  "en":{
    "portal":{
      "home_title":"How can we help you ?"
    }
  }
}
const UNSAVED_CHANGES = {content: { pages: {}, template: { preferences: { } }, portal: {}, translations: {} } }

const BUILDER_SERVICE_STUB = Service.extend({
  translations: MOCK_TRANSLATIONS,
	unsavedChanges: UNSAVED_CHANGES,
  sendToPortal(){
    //do nothing
  },
	postDraft(){
		//do nothing
	},
	initUnsavedChanges(){
		//do nothing
	}
})

const SUPPORTED_LANGUAGES = [
	{
		"id": "da",
		"value": "Danish",
		"primary": false
	},
	{
			"id": "fr",
			"value": "French",
			"primary": false
	},
	{
			"id": "es",
			"value": "Spanish",
			"primary": false
	}
];

const CUSTOM_TRANSLATIONS = {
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

module('Integration | Component | portal-designer/sidebar/edit/text/properties', function(hooks) {
  setupRenderingTest(hooks);
  setupMirage(hooks);
  setupTranslations(hooks);

  hooks.beforeEach(function(){
    this.server.loadFixtures('languages');
    this.owner.lookup('service:store');
    this.owner.register('service:portal-builder', BUILDER_SERVICE_STUB)
    let translationService = this.owner.lookup('service:portal-designer-translations');
    translationService.set('primaryLanguage', {id:'en', value:'English'});
    translationService.set('secondaryLanguage', {id:'de', value:'German'});
    translationService.set('$el',{})
    translationService.set('$el.blur',function(){
      //do nothing
    })
    this.set('portalDesignerTranslations', translationService);
		this.set('portalDesignerTranslations.supportedLanguages', SUPPORTED_LANGUAGES);
		this.set('portalDesignerTranslations.customTranslations', CUSTOM_TRANSLATIONS);
    this.set('togglePlaceholderModal', ()=>{
      //do nothing
    })
  })

  test('it renders the component', async function(assert) { 
    await render(hbs`<PortalDesigner::Sidebar::Edit::Text::Properties 
      @primaryTranslation = {{'English'}}
	    @togglePlaceholderModal = {{this.togglePlaceholderModal}}
    />`);

    assert.dom('.requester-portal-designer-collapsible').exists();
    assert.dom('.text-settings-accordion-body').exists();
  });

  test('clicking on header toggles the panel', async function(assert) {
  
	await render(hbs`<PortalDesigner::Sidebar::Edit::Text::Properties 
            @primaryTranslation = {{'English'}}
            @togglePlaceholderModal = {{this.togglePlaceholderModal}} />`);
    assert.dom('.text-settings-accordion-body').isVisible();
    assert.dom('.ui-accordion-panel-wrapper').exists();
    assert.dom('.ui-accordion-panel-content').exists();
    assert.dom('.ui-accordion-panel-wrapper').hasStyle({ visibility: 'visible' });
    await click('.ui-accordion-header-trigger');
   
    // Call the froalaCommandsAfterCallback with command set to "placeholder_modal"
    this.portalDesignerTranslations.froalaCommandAfterCallback('placeholder_modal');
  });
});
