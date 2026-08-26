import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { render, find } from '@ember/test-helpers';
import hbs from 'htmlbars-inline-precompile';

module('Integration | Component | module-workspaces/edit/basic-details/logo', function(hooks) {
  setupRenderingTest(hooks);

  test('it renders with default state', async function(assert) {
    assert.expect(1);
    this.set('workspaceModel', {
      workspaceLogo: '',
      preferences: { logo_icon: 'chevron-right' }
    });

    await render(hbs`<Admin::ModuleWorkspaces::Edit::BasicDetails::Logo @workspaceModel={{this.workspaceModel}} />`);
    assert.ok(find('[data-test-id="workspace-icon"]'), 'Icon renders');
  });

  test('it should not render workspace info container if cloud type is ESM', async function(assert) {
    assert.expect(1);
    this.set('workspaceModel', {
      workspaceLogo: '',
      preferences: { logo_icon: 'chevron-right' }
    });
    stubCurrentAccount({ cloudType: { name: 'ESM' } });
    await render(hbs`<Admin::ModuleWorkspaces::Edit::BasicDetails::Logo @workspaceModel={{this.workspaceModel}} />`);
    assert.notOk(find('.info-title-container'), 'Info container not rendered');
  });
});
