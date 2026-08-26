import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setProperties } from '@ember/object';
import { render, triggerEvent } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { clickTrigger as basicDropdownClickTrigger } from 'ember-basic-dropdown/test-support/helpers';

import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { setupTranslations } from "freshservice/tests/lib/intl";
import associateTicketActions, { SELECTORS } from 'freshservice/tests/pages/components/module-ams/associate-ticket-actions';

module('Integration | Component | module-ams | associate-ticket-actions', function (hooks) {
  setupRenderingTest(hooks);
  setupMirage(hooks);
  setupTranslations(hooks);
  async function renderComponent({ model, isAssociateBtnDisabled = false, isDifferentWsForAlerts = false, canShowIncidentAssociation = false, triggerBtnPath = '', renderAsDropdown = true }) {
    setProperties(this, {
      model: model,
      isAssociateBtnDisabled: isAssociateBtnDisabled,
      isDifferentWsForAlerts: isDifferentWsForAlerts,
      canShowIncidentAssociation: canShowIncidentAssociation,
      triggerBtnPath: triggerBtnPath,
      renderAsDropdown: renderAsDropdown
    })
    await render(hbs`
      <ModuleAms::AssociateTicketActions
      @triggerBtnPath             = {{this.triggerBtnPath}}
      @isAssociateBtnDisabled			=	{{this.isAssociateBtnDisabled}}
      @isDifferentWsForAlerts			=	{{this.isDifferentWsForAlerts}}
      @canShowIncidentAssociation = {{this.canShowIncidentAssociation}}
      @model											=	{{this.model}}
			@renderAsDropdown           = {{this.renderAsDropdown}}
      />
    `);
  }
  const TEST_ACCOUNT = {
    features: ["major_incident"],
    temp_features: ['mim_impacts_on_ams']
  }

  hooks.beforeEach(function () {
    this.store = this.owner.lookup('service:store');
    const list = this.server.createList("alert", 2);
		const alertItem = this.store.findRecord('alert', list[0].id);
		this.setProperties({
			model: alertItem
		})
    stubCurrentAccount(TEST_ACCOUNT);
  })

  hooks.after(function () {
    this.owner.destroy('service:store');
  });

  test('should render the component without errors', async function (assert) {

    await renderComponent.call(this, { model: this.model });

    assert.ok(associateTicketActions.associateDropdownButton.present, "'Associate Incident' button is rendered properly");
  });

  test('should render actions as dropdown for associate ticket for alert and click major Inc action', async function (assert) {
    await renderComponent.call(this, { model: this.model });

    assert.notOk(associateTicketActions.associateButton.present, "'Associate Incident' button should not rendered");
    await basicDropdownClickTrigger(SELECTORS.associateTicketDropdown);
    assert.equal(associateTicketActions.associateDropdownButton.actionsList.length, 2, "Rendered all the options properly")
    await associateTicketActions.associateMIButton.click();
    assert.equal(this.model.get('incidentType'), 'major_incident', "Incident type is updated properly");
  })

	test('should render actions as dropdown for associate ticket for alerts and click normal Inc action', async function (assert) {
		const alertItems = await this.store.findAll('alert');
		await renderComponent.call(this, { model: alertItems });

		assert.notOk(associateTicketActions.associateButton.present, "'Associate Incident' button should not rendered");
		await basicDropdownClickTrigger(SELECTORS.associateTicketDropdown);
		assert.equal(associateTicketActions.associateDropdownButton.actionsList.length, 2, "Rendered all the options properly")
		await associateTicketActions.associateButton.click();
		assert.equal(alertItems.firstObject?.get('incidentType'), 'incident', "Incident type is updated properly");
	});

  test('should disabled the button as alerts are from different workspace', async function (assert) {
    const TEST_ACCOUNT = {
      features: ["major_incident"],
    }
    stubCurrentAccount(TEST_ACCOUNT);
    const alertItems = await this.store.findAll('alert');
    await renderComponent.call(this, { model: alertItems, isAssociateBtnDisabled: true, isDifferentWsForAlerts: true });

    assert.ok(associateTicketActions.associateDropdownButton.isDisabled, "'Associate Incident' button is disabled");

    await triggerEvent(SELECTORS.associateTicketDropdownWrapper, 'mouseenter');

    const tooltipElement = document.querySelector('[data-tippy-root] .tippy-content');
    assert.ok(
        tooltipElement,
        'should show tooltip'
    );
    assert.equal(
        tooltipElement.textContent.trim(),
        this.intl.t("fs.ams.bulk_actions.disable_different_workspaces"),
        "'Different Workspace' tooltip content is rendered properly"
    );
  });

  test('should disabled the button as selected alerts are already associated', async function (assert) {
    const TEST_ACCOUNT = {
      features: ["major_incident"],
    }
    stubCurrentAccount(TEST_ACCOUNT);
    const alertItems = await this.store.findAll('alert');

    await renderComponent.call(this, { model: alertItems, isAssociateBtnDisabled: true });

    assert.ok(associateTicketActions.associateDropdownButton.isDisabled, "'Associate Incident' button is disabled");
    await triggerEvent(SELECTORS.associateTicketDropdownWrapper, 'mouseenter');

    const tooltipElement = document.querySelector('[data-tippy-root] .tippy-content');
    assert.ok(
        tooltipElement,
        'should show tooltip'
    );
    assert.equal(
        tooltipElement.textContent.trim(),
        this.intl.t("fs.ams.bulk_actions.disable_associated_ticket"),
        "'Already associated' tooltip content is rendered properly"
    );
  });

  test('should render customized button for associate button', async function (assert) {
    const TEST_ACCOUNT = {
      features: ["major_incident"],
    }
    stubCurrentAccount(TEST_ACCOUNT);

    await renderComponent.call(this, { model: this.model, triggerBtnPath: "module-ams/details/alert-association-button" });
    assert.notOk(associateTicketActions.associateButton.present, "'Associate Incident' button should not rendered");
    assert.ok(associateTicketActions.associateButtonAdd.present, "'Associate Incident' custom button is rendered properly");
  });

  test('associationButtonConfig returns both incident and major_incident when isMIMImpactsEnabled is true', async function (assert) {
    stubCurrentAccount({
      features: ["major_incident"],
      temp_features: ['mim_impacts_on_ams']
    });

    await renderComponent.call(this, { model: this.model, renderAsDropdown: false });

    assert.ok(associateTicketActions.associateButton.present, 'Incident button is rendered');
    assert.ok(associateTicketActions.associateMIButtonNonDropdown.present, 'Major incident button is rendered');
  });

  test('associationButtonConfig returns only incident when isMIMImpactsEnabled is false', async function (assert) {
    stubCurrentAccount({
      features: [],
      temp_features: []
    });

    await renderComponent.call(this, { model: this.model, renderAsDropdown: false });

    assert.ok(associateTicketActions.associateButton.present, 'Incident button is rendered');
    assert.notOk(associateTicketActions.associateMIButtonNonDropdown.present, 'Major incident button should not be rendered');
  });

});
