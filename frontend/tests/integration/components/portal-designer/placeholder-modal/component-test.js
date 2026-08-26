import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import Service from '@ember/service';
import { click } from '@ember/test-helpers';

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

module('Integration | Component | portal-designer/placeholder-modal', function(hooks) {
  setupRenderingTest(hooks);
	setupMirage(hooks);
  setupTranslations(hooks);

  hooks.beforeEach(function () {
    this.owner.register('service:portal-builder', BUILDER_SERVICE_STUB);
    let translationService=this.owner.lookup('service:portal-designer-translations');
    this.set('portalDesignerTranslations', translationService);
    this.set('isModalOpen', true);
    this.set('toggleModal', ()=>{
      this.set('isModalOpen', !this.isModalOpen);
    });

  })

  test('it renders', async function(assert) {
    await render(hbs`
    <PortalDesigner::PlaceholderModal
      @isModalOpen = {{this.isModalOpen}}
      @toggleModal = {{this.toggleModal}}
    />`);

    assert.ok(this.element.querySelector('[data-test-placeholders="container"]'), 'it renders modal');

    assert.equal(this.element.querySelectorAll('[data-test-placeholders="notAvailable"]').length, 2, 'no placeholders available');

    assert.ok(true);
  });

  test('it closes modal on close icon click', async function(assert) {
    await render(hbs`
    <PortalDesigner::PlaceholderModal
      @isModalOpen = {{this.isModalOpen}}
      @toggleModal = {{this.toggleModal}}
    />`);

    await click('[data-test-placeholders="close"]');

    assert.notOk(this.element.querySelector('[data-test-placeholders="container"]'), 'modal closed');

  })

  test('it shows placeholders', async function(assert) {

    this.set('portalDesignerTranslations.placeholderForPortal', true);

    await render(hbs`
    <PortalDesigner::PlaceholderModal
      @isModalOpen = {{this.isModalOpen}}
      @toggleModal = {{this.toggleModal}}
    />`);

    assert.ok(this.element.querySelector('[data-test-placeholders="placeholder"]'), 'placeholders rendered');
  })

  test('it closes modal on placeholders click', async function(assert) {

    this.set('portalDesignerTranslations.placeholderForPortal', true);

    await render(hbs`
    <PortalDesigner::PlaceholderModal
      @isModalOpen = {{this.isModalOpen}}
      @toggleModal = {{this.toggleModal}}
    />`);

    await click('[data-test-placeholders="placeholder"]');

    assert.notOk(this.element.querySelector('[data-test-placeholders="container"]'), 'modal closed');

  })

});
