import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import Service from '@ember/service';
import { click, fillIn } from '@ember/test-helpers';
import { setupFroalaEditor } from 'freshservice/tests/lib/test-helpers/setup-froala-editor';

const PRIMARY_TRANSLATION = `<p>Hi, how can we help you ?</p>`;

const LANG_PATH = "portal.home_title";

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

const UPDATE_SECONDARY_TRANSLATIONS_COUNT = function(){
	//do nothing
}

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

// Wait method implemented to account for the froala toggle delay
async function wait(timeout = 500) {
  return new Promise((resolve) => {
    setTimeout(resolve, timeout);
  });
}
module('Integration | Component | portal-designer/custom-translations', function(hooks) {
  setupRenderingTest(hooks);
  setupMirage(hooks);
  setupTranslations(hooks);
	setupFroalaEditor(hooks);

  hooks.beforeEach(function(){
    this.server.loadFixtures('languages');
    this.owner.lookup('service:store');
    this.owner.register('service:portal-builder', BUILDER_SERVICE_STUB)
    let translationService = this.owner.lookup('service:portal-designer-translations');
    translationService.set('primaryLanguage', {id:'en', value:'English'});
		translationService.initTextTranslations(LANG_PATH);
    this.set('portalDesignerTranslations', translationService);
		this.set('portalDesignerTranslations.supportedLanguages', SUPPORTED_LANGUAGES);
		this.set('portalDesignerTranslations.customTranslations', CUSTOM_TRANSLATIONS);
    this.set('isModalOpen', true);
    this.set('toggleModal', ()=>{
      this.set('isModalOpen', !this.isModalOpen);
    });

    this.set('primaryTranslation', PRIMARY_TRANSLATION);

		this.set('updateSecondaryTranslationsCount', UPDATE_SECONDARY_TRANSLATIONS_COUNT)
  })

  test('it renders', async function(assert) {
    await render(hbs`
    <PortalDesigner::CustomTranslations
      @isModalOpen        							= {{this.isModalOpen}}
      @toggleModal        							= {{this.toggleModal}}
      @primaryTranslation 							= {{this.primaryTranslation}}
			@updateSecondaryTranslationsCount = {{this.updateSecondaryTranslationsCount}}
    />`);

    assert.ok(true);
  });

  test('it displays existing translations', async function(assert){

    await render(hbs`
    <PortalDesigner::CustomTranslations
      @isModalOpen        							= {{this.isModalOpen}}
      @toggleModal        							= {{this.toggleModal}}
      @primaryTranslation 							= {{this.primaryTranslation}}
			@updateSecondaryTranslationsCount = {{this.updateSecondaryTranslationsCount}}
    />`);

		assert.equal(this.element.querySelector('[data-test-id="translated-text"]').innerText, 'Hi in Danish', 'displays existing translation');
  })

  test('it deletes existing translation', async function(assert){

    await render(hbs`
    <PortalDesigner::CustomTranslations
      @isModalOpen        							= {{this.isModalOpen}}
      @toggleModal        							= {{this.toggleModal}}
      @primaryTranslation 							= {{this.primaryTranslation}}
			@updateSecondaryTranslationsCount = {{this.updateSecondaryTranslationsCount}}
    />`);

    assert.equal(this.element.querySelector('[data-test-id="translated-text"]').innerText, 'Hi in Danish', 'displays existing translation');

    await click('[data-test-id="delete-card"]');

    assert.notOk(this.element.querySelector('[data-test-id="translated-text"]'), 'deleted existing translation');

  })

  test('it closes modal', async function(assert){

    await render(hbs`
    <PortalDesigner::CustomTranslations
      @isModalOpen        							= {{this.isModalOpen}}
      @toggleModal        							= {{this.toggleModal}}
      @primaryTranslation 							= {{this.primaryTranslation}}
			@updateSecondaryTranslationsCount = {{this.updateSecondaryTranslationsCount}}
    />`);

    await click('[data-test-id="modal-cancel"]');

    assert.notOk(this.element.querySelector('[data-test-id="translation-modal"]'), 'modal closed on cancel');

    this.toggleModal();

    assert.ok(this.element.querySelector('[data-test-id="translation-modal"]'), 'modal opened');

    await click('[data-test-id="ember-modal-close"]');

    assert.notOk(this.element.querySelector('[data-test-id="translation-modal"]'), 'modal closed on close icon click');

    this.toggleModal();

    assert.ok(this.element.querySelector('[data-test-id="translation-modal"]'), 'modal opened');

    await click('[data-test-id="modal-submit"]');

    assert.notOk(this.element.querySelector('[data-test-id="translation-modal"]'), 'modal closed on save');

  })

  test('it adds and saves new translation', async function(assert){

    this.set('portalDesignerTranslations.placeholderModalStatus', ()=>false);
    this.set('portalDesignerTranslations.customTranslations.da', '');

    await render(hbs`
    <PortalDesigner::CustomTranslations
      @isModalOpen        							= {{this.isModalOpen}}
      @toggleModal        							= {{this.toggleModal}}
      @primaryTranslation 							= {{this.primaryTranslation}}
			@updateSecondaryTranslationsCount = {{this.updateSecondaryTranslationsCount}}
    />`);

    await click('.ember-power-select-trigger');

    await click('[data-option-index="0"]');

    await click('[data-test-id="translated-text"]'); //?clicking text to toggle froala editor

    await wait();

    await fillIn('.fr-translation-editor .fr-element.fr-view', 'Hi in Danish');

    await click('[data-test-id="translation-modal"]'); //?clicking outside

    assert.ok(this.element.querySelector('[data-test-id="translated-text"]'), 'new translation card added');

    await click('[data-test-id="modal-submit"]');

    assert.equal(this.get('portalDesignerTranslations.customTranslations.da.portal.home_title'), 'Hi in Danish', 'new translation saved');
  })

});
