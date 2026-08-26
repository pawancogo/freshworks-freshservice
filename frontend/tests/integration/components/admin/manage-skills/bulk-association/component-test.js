import sinon from 'sinon';
import page from 'freshservice/tests/pages/components/admin/manage-skills/list';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';

import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';


module('Integration | Component | admin/manage-skills/bulk-association', function(hooks) {
  setupRenderingTest(hooks);
  setupMirage(hooks);
  setupTranslations(hooks);
  setupSinonSandbox(hooks);

  hooks.beforeEach(function() { 
    this.setProperties({
      selectedAgentIds: [1, 2],
      maxSkillsLimit: 10,
      afterSave: sinon.spy(),
      onClose: sinon.spy()
    });
  });

  async function renderComponent(context, args = {}) {
    context.setProperties(args);
    await render(hbs`<Admin::ManageSkills::BulkAssociation
      @selectedAgentIds={{this.selectedAgentIds}}
      @maxSkillsLimit={{this.maxSkillsLimit}}
      @afterSave={{this.afterSave}}
      @onClose={{this.onClose}}
    />`);
  }

  test('should render the bulk associate dialog with proficiency dropdown', async function(assert) {
    await renderComponent(this);
    assert.ok(page.bulkAssociationModal.isVisible, 'Bulk association modal is visible');
		assert.ok(page.bulkAssociationModal.expertSkillsDropdown.isVisible, 'Expert skills dropdown is visible');
		assert.ok(page.bulkAssociationModal.intermediateSkillsDropdown.isVisible, 'Intermediate skills dropdown is visible');
		assert.ok(page.bulkAssociationModal.beginnerSkillsDropdown.isVisible, 'Beginner skills dropdown is visible');
  });

  test('associate button should be disable and show error alert if maxSkillsLimit exceeds', async function(assert) {
    await renderComponent(this, { maxSkillsLimit: 2 });
    // Select skills and submit
		await page.selectSkillInDropdown('expert', 'Issue');
		await page.selectSkillInDropdown('intermediate', 'Request');
		await page.selectSkillInDropdown('beginner', 'Notification');
		assert.ok(page.bulkAssociationModal.maxLimitAlert.isVisible, 'Max limit alert is visible');
    assert.ok(page.bulkAssociationModal.submitButton.isDisabled, 'Submit button is visible');
  });

  test('should calculate the limitExceed as maxLimit if selectedAgent is empty array ', async function(assert) {
    await renderComponent(this, { maxSkillsLimit: 2,  selectedAgentIds: []});
    // Select skills and submit
		await page.selectSkillInDropdown('expert', 'Issue');
		await page.selectSkillInDropdown('intermediate', 'Request');
		await page.selectSkillInDropdown('beginner', 'Notification');
		assert.ok(page.bulkAssociationModal.maxLimitAlert.isVisible, 'Max limit alert is visible');
    assert.ok(page.bulkAssociationModal.submitButton.isDisabled, 'Submit button should be disabled');
  });

  test('should call default flashMessage service if not given in template args', async function(assert) {
    this.server.put('/api/_/skills/agent-skills/associate', () => {
			throw new Error('Bulk association failed');
		});
    const dangerFlash = spyFlashMessage('danger');
    await renderComponent(this);

		await page.selectSkillInDropdown('expert', 'Issue');
		await page.selectSkillInDropdown('intermediate', 'Request');
		await page.selectSkillInDropdown('beginner', 'Notification');

    assert.notOk(page.bulkAssociationModal.submitButton.isDisabled, 'Submit button should be enabled');

    await page.bulkAssociationModal.submitButton.click();

    assert.ok(dangerFlash.calledOnce, 'Error flash message was shown');
  });

  test('should call the parent flashMessageHandler if send as template args ', async function(assert) {
    this.server.put('/api/_/skills/agent-skills/associate', () => {
			throw new Error('Bulk association failed');
		});

    this.flashMessageHandlerSpy = sinon.spy();

    await render(hbs`<Admin::ManageSkills::BulkAssociation
      @selectedAgentIds={{this.selectedAgentIds}}
      @maxSkillsLimit={{this.maxSkillsLimit}}
      @afterSave={{this.afterSave}}
      @onClose={{this.onClose}}
      @flashMessageHandler={{this.flashMessageHandlerSpy}}
    />`);

		await page.selectSkillInDropdown('expert', 'Issue');
		await page.selectSkillInDropdown('intermediate', 'Request');
		await page.selectSkillInDropdown('beginner', 'Notification');

    assert.notOk(page.bulkAssociationModal.submitButton.isDisabled, 'Submit button should be enabled');

    await page.bulkAssociationModal.submitButton.click();

    assert.ok(this.flashMessageHandlerSpy.calledOnce, 'Error flash message was shown');
  });
});
