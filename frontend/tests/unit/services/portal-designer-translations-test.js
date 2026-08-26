import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import Service from '@ember/service';
import { set } from '@ember/object';
import PLACEHOLDERS_LIST from 'freshservice/constants/portal-designer/designer-placeholders';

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
	initUnsavedChanges(){
		//do nothing
	}
})

module('Unit | Service | portal-designer-translations', function(hooks) {
  setupTest(hooks);
	setupTranslations(hooks);

  hooks.beforeEach(function () {
    this.owner.register('service:portal-builder', BUILDER_SERVICE_STUB);
		this.placeholdersList = PLACEHOLDERS_LIST(this.intl);
  })
  // Replace this with your real tests.
  test('it exists', function(assert) {
    let service = this.owner.lookup('service:portal-designer-translations');
    assert.ok(service);
  });

  test('it updates translation', function(assert){
    let service = this.owner.lookup('service:portal-designer-translations');
		service.set('customTranslations', {});
    service.updateTranslation('en.portal.home_title', 'How are you ?');
    assert.equal(service.customTranslations.en.portal.home_title, 'How are you ?', 'translation updated');
  });

  test('it updates placeholders', function(assert){
    let service = this.owner.lookup('service:portal-designer-translations');

    service.updatePlaceholders(["user_info.first_name", "portal.name"]);

    assert.deepEqual(service.usedPlaceholders, ["{{user_info.first_name}}", "{{portal.name}}"], "used placeholders updated")

    set(service, 'placeholderForPortal', false);
    let allowedPlaceholders = service.allowedPlaceholderOptions;
    let allowedPlaceholdersExpected = [
      {
          "category": this.intl.t('portal_designer.placeholders.requester'),
          "placeholders": [
              {
                  "name": this.intl.t('portal_designer.placeholders.requester_first_name'),
                  "value": "{{user_info.first_name}}"
              }
          ]
      },
      {
          "category": this.intl.t('portal_designer.placeholders.helpdesk'),
          "placeholders": [
              {
                  "name": this.intl.t('portal_designer.placeholders.helpdesk_name'),
                  "value": "{{portal.name}}"
              }
          ]
      }
  ]
    assert.deepEqual(allowedPlaceholders, allowedPlaceholdersExpected, 'allowed placeholders updated');

    set(service, 'placeholderForPortal', true);
    let placeholderForPortal = service.allowedPlaceholderOptions;
    assert.deepEqual(placeholderForPortal, this.placeholdersList, 'allowed all placeholders for portal');
  })

});
