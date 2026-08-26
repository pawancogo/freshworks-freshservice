import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import workspaceName from 'freshservice/tests/pages/components/admin/servicebot/slack/workspace-name';

module('Integration | Component | admin/servicebot/slack/workspace-name', function(hooks) {
  setupRenderingTest(hooks);

	function renderComponent(){
		return render(hbs`
				<Admin::Servicebot::Slack::WorkspaceName
					@workspaceName = {{this.workspaceName}}
				/>
			`);
	}

  test('Should render workspace name', async function(assert) {
		this.workspaceName = 'FW Buzz';
    await renderComponent();

    assert.ok(workspaceName.isVisible, 'should render workspace name component');
  });

  test('Should not render workspace name when workspace name not passed', async function(assert) {

    await renderComponent();

    assert.notOk(workspaceName.isVisible, 'should not render workspace name component');
  });
});
