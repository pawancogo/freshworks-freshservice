import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, click, fillIn, find } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupTranslations } from 'freshservice/tests/lib/intl';

module('Integration | Component | admin/module-workspaces/list/table/increase-limit', function(hooks) {
  setupRenderingTest(hooks);
  setupTranslations(hooks);


  test('it renders correctly', async function(assert) {
    assert.expect(1);
    await render(hbs`<Admin::ModuleWorkspaces::List::Table::IncreaseLimit/>`);

    assert.dom('.limit-dropdown').exists('Dropdown renders correctly');
  });

  test('it opens the dropdown and displays the form', async function(assert) {
    assert.expect(2);

    await render(hbs`<Admin::ModuleWorkspaces::List::Table::IncreaseLimit/>`);
    
    // Open dropdown
    await click('.limit-dropdown button');
    assert.dom('.limit-dropdown-content').exists('Dropdown content is visible');
    assert.dom('.increase-limit-form').exists('Form is displayed when dropdown is open');
  });

  test('submit button is enabled only when required fields are filled', async function(assert) {
    assert.expect(2);

    await render(hbs`<Admin::ModuleWorkspaces::List::Table::IncreaseLimit/>`);

    // Open dropdown
    await click('.limit-dropdown button');

    // Initially disabled
    assert.dom('.btn-primary').isDisabled('Submit button is disabled when fields are empty');

    // Fill in fields
    await fillIn('input', '5');
    await fillIn('textarea', 'Need additional workspaces for testing purposes.');

    // Should now be enabled
    assert.dom('.btn-primary').isNotDisabled('Submit button is enabled when fields are filled');
  });

  test('it shows success state after submitting', async function(assert) {
    assert.expect(1);

    // Stub the fetch service
    this.owner.lookup('service:fetch').request = async () => Promise.resolve();

    await render(hbs`<Admin::ModuleWorkspaces::List::Table::IncreaseLimit/>`);

    // Open dropdown
    await click('.limit-dropdown button');

    // Fill in fields
    await fillIn('input', '5');
    await fillIn('textarea', 'Need additional workspaces for testing purposes.');

    // Submit form
    await click('.btn-primary');

    // Assert success state
    assert.ok(find('.empty-state-messages .empty-message').textContent.includes('workspaces.successful_ws_inc_req.point_1'), 'Success state is displayed after successful submission')
  });

  test('it shows failure state if submission fails', async function(assert) {
    assert.expect(1);

    // Stub the fetch service to throw an error
    this.owner.lookup('service:fetch').request = async () => {
      throw new Error('Network Error');
    };

    await render(hbs`<Admin::ModuleWorkspaces::List::Table::IncreaseLimit/>`);

    // Open dropdown
    await click('.limit-dropdown button');

    // Fill in fields
    await fillIn('input', '5');
    await fillIn('textarea', 'Need additional workspaces for testing purposes.');

    // Submit form
    await click('.btn-primary');

    // Assert failure state
    assert.ok(find('[data-test--failure-state-try-again-btn]'), 'Failure state is displayed after failed submission')
  });

  test('clearing form works correctly', async function(assert) {
    assert.expect(2);

    await render(hbs`<Admin::ModuleWorkspaces::List::Table::IncreaseLimit/>`);

    // Open dropdown
    await click('.limit-dropdown button');

    // Fill in fields
    await fillIn('input', '5');
    await fillIn('textarea', 'Need additional workspaces for testing purposes.');

    // Close the dropdown
    await click('.limit-body .close-icon');

    // Reopen and check that fields are cleared
    await click('.limit-dropdown button');
    assert.dom('input').hasValue('', 'Number of workspaces field is cleared');
    assert.dom('textarea').hasValue('', 'Reason field is cleared');
  });
});