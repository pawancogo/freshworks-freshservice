import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, click } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupTranslations } from "freshservice/tests/lib/intl";
import { setupMirage } from 'ember-cli-mirage/test-support';
import { LOCATION_FORM } from 'freshservice/constants/clients/forms';
import translatePaths from 'freshservice/utils/translate-path-value';

module('Integration | Component | module-clients | details | add-edit-form', function(hooks) {
  setupRenderingTest(hooks);
	setupTranslations(hooks);
  setupMirage(hooks);

  test('MSP_ENV: it renders', async function(assert) {
    assert.expect(2);
    this.setProperties({
      showEditModal: true,
      formSchema: translatePaths(LOCATION_FORM, this.intl),
      submitAction: () => {},
      model: {},
      update: () => {},
      onModelClose: () =>{
        assert.ok('Model close called')
      },
      showErrors: false
    })

    await render(hbs`
     <ModuleClients::Details::AddEditForm
        @toggleModal={{this.showEditModal}}
        @submitAction={{this.saveLocation}}
        @submitText="Update"
        @modalClassBindings="client-location-edit-modal"
        @modalTitle="Edit location"
        @schema={{this.formSchema}}
        @model={{this.model}}
        @update={{this.update}}
        @onModelClose={{this.onModelClose}}
        @showErrors={{this.showErrors}}
        />`
    );

    assert.dom('.client-location-edit-modal').exists();
    await click('.client-location-edit-modal .ember-modal-close');
  });
});