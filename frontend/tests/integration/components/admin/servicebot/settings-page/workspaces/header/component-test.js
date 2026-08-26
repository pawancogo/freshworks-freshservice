import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, settled } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import {
	getSinonContext,
	setupSinonSandbox
} from 'freshservice/tests/lib/sinon-context';
import commonUtils from 'freshservice/utils/common';
import workspaceConfigHeader from 'freshservice/tests/pages/components/admin/servicebot/settings/multi-workspace/workspace-config-header';

module(
	'Integration | Component | admin/servicebot/settings-page/workspaces/header',
	function (hooks) {
		setupRenderingTest(hooks);
		setupSinonSandbox(hooks);

		function renderComponent() {
			return render(hbs`
			<Admin::Servicebot::SettingsPage::Workspaces::Header
					@authUrl={{this.authUrl}}
					@addedWorkspacesCount = {{this.workspacesCount}}
				/>
			`);
		}

		hooks.beforeEach(function () {
			this.authUrl = '/test';
			this.workspacesCount = 2;
			this.intl = this.owner.lookup('service:intl');
		});

		test('it should invoke open url with virtual agent feature', async function (assert) {
			const sinon = getSinonContext();
			sinon.stub(commonUtils, 'openUrl');

			await renderComponent();

			assert.ok(
				workspaceConfigHeader.addWorkspaceButton.isVisible,
				'Should render add workspace button'
			);

			//Tootip assertion
			workspaceConfigHeader.addWorkspaceButton.hover();
			await settled();
			
			const tooltipElement = document.querySelector('[data-tippy-root] .tippy-content');
			assert.notOk(
				tooltipElement,
				'should not render tooltip when add workspace not disabled'
			);

			await workspaceConfigHeader.addWorkspaceButton.click();

			assert.ok(
				commonUtils.openUrl.calledOnceWith(
					`${this.authUrl}?features=${encodeURIComponent(
						'virtual_agent'
					)}&create_channel=true`
				),
				'should invoke open url with virtual agent feature alone passed to the query param'
			);
		});

		test('it should disable add workspace button when workspace limit is reached', async function (assert) {
			this.workspacesCount = 10; //10 is the workspace limit
			await renderComponent();

			assert.ok(
				workspaceConfigHeader.addWorkspaceButton.isDisabled,
				'Should disable add workspace button'
			);

			await workspaceConfigHeader.addWorkspaceButton.hover();
			await settled();
			
			const tooltipElement = document.querySelector('[data-tippy-root] .tippy-content');
			assert.ok(
				tooltipElement,
				'should show tooltip when workspace limit is reached'
			);
			
			assert.equal(
				tooltipElement.textContent.trim(),
				this.intl.t('fs.servicebot.workspaces.workspace_limit_reached'),
				'should show expected message on tooltip'
			);
		});
	}
);
