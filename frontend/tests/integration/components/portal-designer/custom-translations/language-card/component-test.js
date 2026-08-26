import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import Service from '@ember/service';
import { setupFroalaEditor } from 'freshservice/tests/lib/test-helpers/setup-froala-editor';




const MOCK_TRANSLATIONS = {
  "en":{
    "portal":{
      "home_title":"How can we help you ?"
    }
  }
}

const BUILDER_SERVICE_STUB = Service.extend({
  translations: MOCK_TRANSLATIONS,
  sendToPortal(){
    //do nothing
  }
})

module('Integration | Component | portal-designer/custom-translations/language-card', function(hooks) {
  setupRenderingTest(hooks);
  setupMirage(hooks);
  setupFroalaEditor(hooks);

  hooks.beforeEach(async function(){
    this.owner.register('service:portal-builder', BUILDER_SERVICE_STUB)
    let translationService = this.owner.lookup('service:portal-designer-translations');
    translationService.set('placeholderModalStatus', ()=>false);
    translationService.set('primaryLanguage', {code:'en', name:'English'});
    this.set('portalDesignerTranslations', translationService);
    this.set('cardLabel', 'Title');
    this.set('onUpdate', ()=>{
      //do nothing
    });
    this.set('onDelete', ()=>{
      //do nothing
    })
    this.set('langCode', 'fr');
    this.set('langName', 'French');
    this.set('translation', 'Comment pouvons-nous vous aider ?');
		await import('froala-editor');

  })
  test('it renders primary translation card', async function(assert) {

    this.set('langCode', 'en');
    this.set('langName', 'English');
    this.set('translations', 'How can we help you ?');
    this.set('isPrimaryLang', true);

    await render(hbs`
      <PortalDesigner::CustomTranslations::LanguageCard
        @langCode       = {{this.langCode}}
        @langName       = {{this.langName}}
        @translation    = {{this.translation}}
        @isPrimaryLang  = {{this.isPrimaryLang}}
        @label          = {{this.cardLabel}}
        @onUpdate       = {{this.onUpdate}}
      />
    `);
    assert.notOk(this.element.querySelector('[data-test-id="delete-card"]'), 'no delete option');
    assert.notOk(this.element.querySelector('[data-test-id="translated-text"]'), 'no edit option');
    assert.equal(this.element.querySelector('.header-title').textContent, 'English');

  });

  test('it renders supported language translation card', async function(assert) {
    await render(hbs`
      <PortalDesigner::CustomTranslations::LanguageCard
        @langCode    = {{this.langCode}}
        @langName    = {{this.langName}}
        @translation = {{this.translation}}
        @label       = {{this.cardLabel}}
        @onUpdate    = {{this.onUpdate}}
        @onDelete    = {{this.onDelete}}
      />
    `);

    assert.ok(this.element.querySelector('[data-test-id="delete-card"]'), 'delete option');
    assert.ok(this.element.querySelector('[data-test-id="translated-text"]'), 'edit option');
  });

  test('it updates the translation on edit', async function(assert) {
  
    this.set('enableFroala', true);
    this.set('isPrimaryLang', false);

    await render(hbs`
      <PortalDesigner::CustomTranslations::LanguageCard
        @langCode       = {{this.langCode}}
        @langName       = {{this.langName}}
        @translation    = {{this.translation}}
        @enableFroala  = {{this.enableFroala}}
        @label          = {{this.cardLabel}}
        @onUpdate       = {{this.onUpdate}}
      />
    `);
    const inputElement = this.element.querySelector('[data-test-id="translated-text"]');
    assert.equal(this.element.querySelector('.header-title').textContent, 'French');
    assert.equal(this.element.querySelector('[data-test-id="translated-text"]').textContent, 'Comment pouvons-nous vous aider ?');
    await inputElement.dispatchEvent(new Event('click'));
  });
  

  test('it triggers the onDelete callback action on delete', async function(assert) {

    this.set('onDelete', () => {
      assert.ok(true, 'onDelete callback action is triggered');
    });

    await render(hbs`
      <PortalDesigner::CustomTranslations::LanguageCard
        @langCode    = {{this.langCode}}
        @langName    = {{this.langName}}
        @translation = {{this.translation}}
        @label       = {{this.cardLabel}}
        @onUpdate    = {{this.onUpdate}}
        @onDelete    = {{this.onDelete}}
      />
    `);

    const deleteButton = this.element.querySelector('[data-test-id="delete-card"]');
    await deleteButton.click();
  });

  test('it renders primary language translation card with no edit or delete options', async function(assert) {
    this.set('isPrimaryLang', true);

    await render(hbs`
      <PortalDesigner::CustomTranslations::LanguageCard
        @langCode       = {{this.langCode}}
        @langName       = {{this.langName}}
        @translation    = {{this.translation}}
        @isPrimaryLang  = {{this.isPrimaryLang}}
        @label          = {{this.cardLabel}}
        @onUpdate       = {{this.onUpdate}}
      />
    `);

    assert.notOk(this.element.querySelector('[data-test-id="delete-card"]'), 'no delete option');
    assert.notOk(this.element.querySelector('[data-test-id="translated-text"]'), 'no edit option');
    assert.equal(this.element.querySelector('.header-title').textContent, 'French');
    
  });
});
