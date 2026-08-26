import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from "ember-cli-mirage/test-support";
import { render, click, fillIn } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { Response } from 'ember-cli-mirage';
import spyFlashMessage from "freshservice/tests/lib/spy-flash-message";
import { setupSinonSandbox, getSinonContext } from "freshservice/tests/lib/sinon-context";

module('Integration | Component | module-journeys-details-show/request-edit-form/component', function (hooks) {
  setupRenderingTest(hooks);
  setupTranslations(hooks);
	setupMirage(hooks);
  setupSinonSandbox(hooks);

  hooks.beforeEach(async function () {
    this.store = this.owner.lookup('service:store');
    this.sinon = getSinonContext();
    let user = this.server.create('user');
    const journeyRequest = this.server.create('journey-request', {
      title: "L3 designer onboarding journey for Nick Hilton",
      displayId: 1,
      humanDisplayId: '#JNY-101',
      status: 'IN_PROGRESS',
      requester: user,
      requestedFor: user,
      owner: user
    });
    this.journeyRequest = await this.store.findRecord('journey-request', journeyRequest.displayId);
    this.journeyRequestId = this.journeyRequest.displayId;
    this.toggleTitleEditModal = () => {
      this.set('showTitleEditModal', !this.showTitleEditModal);
    };
  });

  async function renderComponent() {
		await render(hbs`
			<ModuleJourneys::RequestDetails::RequestEditForm
        @toggleTitleEditModal = {{this.toggleTitleEditModal}}
        @journeyRequest       = {{this.journeyRequest}}
        @meta                 = {{this.meta}}
      />`);
	}

  test('Renders the request edit form', async function (assert) {
    assert.expect(5);
    await renderComponent();
    assert.dom('[data-test-id="edit-title-form"]').exists('The edit title form is shown');
    assert.dom('[data-test-id="edit-title-form"] [data-test-field-name="title"] input').hasValue('L3 designer onboarding journey for Nick Hilton');
    
    await fillIn('[data-test-id="edit-title-form"] [data-test-field-name="title"] input', '');
    await click('[data-test-id="edit-title-form-submit"]');
    assert.dom('[data-test-id="edit-title-form"] [data-test-field-name="title"] .form-field--errors').hasText("This field can't be blank");
    await fillIn('[data-test-id="edit-title-form"] [data-test-field-name="title"] input', 'New title');
    await click('[data-test-id="edit-title-form-submit"]');
    assert.dom('[data-test-id="edit-title-form"] [data-test-field-name="title"] .form-field--errors').hasText('');
    await click('[data-test-id="modal-cancel"]');
    assert.dom('[data-test-id="edit-title-form"]').doesNotExist('The edit title form is not shown');
  });

  test('Renders the request edit form with requested for field', async function (assert) {
    assert.expect(4);
    this.meta = {
      is_request_for_required: true
    };
    this.server.get('/lookup_choices', () => {
      return new Response(200, {}, {
        results: [
          { id: 1, value: 'John Doe', email: 'john.doe@example.com' },
          { id: 2, value: 'Jane Doe', email: 'jane.doe@example.com' }
        ]
      });
    });
    this.journeyRequest.set('requestedFor', null);
    const successFlash = spyFlashMessage('success');

    await renderComponent();
    await click('[data-test-id="edit-title-form-submit"]');
    assert.dom('[data-test-field-name="requestedFor"] .form-field--errors').hasText('This field can\'t be blank');
    await click('[data-test-field-name="requestedFor"] .ember-power-select-trigger');
    await fillIn('.ember-power-select-search-input', 'John');
    await click('.ember-power-select-options .ember-power-select-option:first-child');
    await click('[data-test-id="edit-title-form-submit"]');

    assert.dom('.ember-modal-cancel-confirm').exists('The reassignment confirmation modal is shown');
    await click('[data-test-id="cancel-confirmation-cancel"]');
    assert.dom('.ember-modal-cancel-confirm').doesNotExist('The reassignment confirmation modal is not shown'); 

    await click('[data-test-id="edit-title-form-submit"]');
    await click('[data-test-id="cancel-confirmation-submit"]');

    assert.ok(successFlash.calledOnceWithExactly(this.intl.t('fs.journeys.journey_requests.request_updated')), 'Success flash message is shown');
   
  });
});