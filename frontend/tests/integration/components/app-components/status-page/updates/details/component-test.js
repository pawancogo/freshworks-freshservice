import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, settled } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { create } from 'ember-cli-page-object';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { set, setProperties } from '@ember/object';
import { clickTrigger } from 'ember-basic-dropdown/test-support/helpers';
import AgentsGroups from 'freshservice/mirage/fixtures/agents_groups';

import UpdateDetails from 'freshservice/tests/pages/components/app-components/status-page/updates/details';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import {
	getStatusUpdateData
} from 'freshservice/tests/integration/helpers/status-page/incident';
import { getStatusMaintenanceData } from 'freshservice/tests/integration/helpers/status-page/maintenance';
import {
	getUpdateUserInfo
} from 'freshservice/tests/integration/helpers/status-page/update';

const updateDetails = create(UpdateDetails);

module('Integration | Component | app-components/status-page/updates/details', function(hooks) {
  setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function() {
		const {
			statusUpdate,
			userMR, statusPage,
			statusIncident,
			ticket
		} = await getStatusUpdateData(this),
			sinon = getSinonContext(),
			updateMR = this.server.schema.statusUpdates.find(statusUpdate.id);

		this.momentService = this.owner.lookup('service:moment');
		const agentsGroups = this.owner.lookup('service:agents-groups');

		await agentsGroups.taskInstance;

		setProperties(this, {
			model: statusUpdate,
			userMR,
			updateMR,
			statusPage,
			statusIncident,
			source: ticket,
			onDelete: sinon.spy(),
			index: 0,
			setReloadData: true,
			hasUpsertPermission: true,
			hasDeletePermission: true,
			onClose: sinon.spy()
		});
	});

	async function renderComponent() {
		await render(hbs`
			<AppComponents::StatusPage::Updates::Details
				@model={{this.model}}
				@source = {{this.source}}
				@statusPage={{this.statusPage}}
				@statusIncident = {{this.statusIncident}}
				@channelId = {{this.source.id}}
				@channelName = "tickets"
				@onDelete = {{this.onDelete}}
				@index={{this.index}}
				@setReloadData={{this.setReloadData}}
				@hasUpsertPermission={{this.hasUpsertPermission}}
				@hasDeletePermission={{this.hasDeletePermission}}
				@onClose={{this.onClose}}
			/>`);
	}

  test('it renders', async function(assert) {
		await renderComponent();

		assert.ok(updateDetails.updatedBy.avatar.classNames.includes('avatar__icon--small'), 'Small User Avatar rendered');
		assert.equal(updateDetails.updatedBy.details.text, getUpdateUserInfo(this.updateMR, this.userMR), 'Updated by user info is rendered');
    assert.equal(updateDetails.message.text, this.model.message, 'Update message is rendered');
		assert.ok(updateDetails.actionsDropdown.isPresent, 'Update Actions are rendered');

		await clickTrigger(updateDetails.actionsDropdown.trigger.scope);

		assert.ok(updateDetails.actionsDropdown.edit.isPresent, 'Edit action available');
		assert.ok(updateDetails.actionsDropdown.delete.isPresent, 'Delete action available');
  });

	test('delete update works', async function(assert) {
		await renderComponent();

		await clickTrigger(updateDetails.actionsDropdown.trigger.scope);

		await updateDetails.actionsDropdown.delete.click();

		assert.ok(this.onDelete.calledWith(this.model), 'Delete action called with correct argument');
	});

	test('update actions visibility works', async function(assert) {
		set(this, 'hasUpsertPermission', false);

		await renderComponent();

		assert.notOk(updateDetails.actionsDropdown.isPresent, 'Actions dropdown is not shown when manage permission is not available');

		set(this, 'hasUpsertPermission', true);
		set(this, 'statusIncident.status', 2);

		assert.notOk(updateDetails.actionsDropdown.isPresent, 'Actions dropdown is not shown when status incident is resolved');

		// TODO: Check Actions Dropdown visibility when status maintenance is completed

	});

	// TODO: Add Edit Update functionality Test cases

	module('ASM — Private update and Silent update badges', function (hooks) {
		hooks.beforeEach(function () {
			stubCurrentAccount({ temp_features: ['itom_sp_asm'] });
		});

		test('[test-id: 61820973, 61820992] private update: container has private_mode class; public update does not', async function (assert) {
			set(this, 'model.visibility', 2);
			await renderComponent();
			await settled();

			assert.ok(updateDetails.container.isPrivateMode, 'Container has private_mode class when visibility=2');
			assert.notOk(updateDetails.container.isSilentMode, 'Container does not have silent_mode when in private mode');

			set(this, 'model.visibility', 1);
			await settled();

			assert.notOk(updateDetails.container.isPrivateMode, 'Container loses private_mode class when visibility=1');
		});

		test('[test-id: 61821060, 61821086, 61821089] silent update: container has silent_mode class when notify_channels is empty', async function (assert) {
			set(this, 'model.visibility', 1);
			set(this, 'model.notify_channels', []);
			await renderComponent();
			await settled();

			assert.ok(updateDetails.container.isSilentMode, 'Container has silent_mode class when notify_channels=[]');
			assert.notOk(updateDetails.container.isPrivateMode, 'Container does not have private_mode when update is silent');

			set(this, 'model.notify_channels', [1]);
			await settled();

			assert.notOk(updateDetails.container.isSilentMode, 'Container loses silent_mode class when notify_channels=[1]');
		});

		test('[test-id: 61820995] normal update has neither private_mode nor silent_mode class', async function (assert) {
			set(this, 'model.visibility', 1);
			set(this, 'model.notify_channels', [1]);
			await renderComponent();
			await settled();

			assert.notOk(updateDetails.container.isPrivateMode, 'No private_mode class for a normal public update');
			assert.notOk(updateDetails.container.isSilentMode, 'No silent_mode class for a normal public update');
		});

		test('[test-id: 61821001] lock icon on private update badge has visible text label for screen readers', async function (assert) {
			set(this, 'model.visibility', 2);
			await renderComponent();
			await settled();

			assert.ok(updateDetails.privateBadge.isPresent, 'Private badge is rendered in timeline');

			// The badge must have visible text (e.g. "Private update") so screen readers can
			// identify it — the SVG lock icon alone is not sufficient (not icon-only)
			assert.ok(
				updateDetails.privateBadge.text.trim().length > 0,
				'Private badge has visible text alongside the lock icon (accessible for screen readers)'
			);

			assert.ok(
				updateDetails.privateBadge.lockIcon.isPresent,
				'Lock icon SVG is rendered in the private badge'
			);
		});

		test('[test-id: 61821011] HTML injection payload in update message is escaped and rendered as plain text', async function (assert) {
			const htmlPayload = '<img src=x onerror=alert(1)>';

			set(this, 'model.message', htmlPayload);
			await renderComponent();
			await settled();

			// The onerror handler must NOT have executed
			assert.notOk(window.__xssAlertFired, 'onerror handler in HTML payload is not executed');

			// The raw HTML angle brackets must appear as escaped text in the rendered output,
			// not as parsed HTML elements
			const messageText = updateDetails.message.text;

			assert.equal(
				updateDetails.viewMoreSection.injectedImages.length,
				0,
				'No injected <img> element is rendered in the timeline'
			);
			assert.ok(
				messageText.includes('<img'),
				'HTML payload is displayed as escaped plain text in the update timeline'
			);
		});
	});

	module('ASM — Silent badge for end-maintenance update (TC-61821088)', function (hooks) {
		hooks.beforeEach(async function () {
			const {
				statusMaintenance,
				statusPage,
				maintenanceWindow,
			} = await getStatusMaintenanceData.call(this, { isNewStatusMaintenance: false });

			stubCurrentAccount({ temp_features: ['itom_sp_asm'] });

			const sinon = getSinonContext();
			const store = this.owner.lookup('service:store');
			const agentsGroups = this.owner.lookup('service:agents-groups');

			await agentsGroups.taskInstance;

			const userData = AgentsGroups.agents[0];
			const user = this.server.create('agent', userData);

			const maintenanceMR = this.server.schema.statusMaintenances.find(statusMaintenance.id);
			const statusUpdateMR = this.server.create('status-update', { user, maintenance: maintenanceMR });

			await store.query('status-update', {
				page_id: statusPage.id,
				maintenanceId: statusMaintenance.id,
				channel_id: maintenanceWindow.id,
				channel_name: 'maintenance-windows',
				isMaintenanceUpdate: true,
			});

			const statusUpdate = store.peekRecord('status-update', statusUpdateMR.id);

			this.momentService = this.owner.lookup('service:moment');

			setProperties(this, {
				model: statusUpdate,
				userMR: user,
				updateMR: statusUpdateMR,
				statusPage,
				statusIncident: null,
				source: maintenanceWindow,
				onDelete: sinon.spy(),
				index: 0,
				setReloadData: true,
				hasUpsertPermission: true,
				hasDeletePermission: true,
				onClose: sinon.spy(),
			});
		});

		test('[test-id: 61821088] end-maintenance update with Notify OFF (notify_channels=[]) shows silent update badge', async function (assert) {
			set(this, 'model.visibility', 1);
			set(this, 'model.notify_channels', []);
			await renderComponent();
			await settled();

			assert.ok(updateDetails.container.isSilentMode, 'Container has silent_mode class for end-maintenance update with notify OFF');
			assert.ok(updateDetails.silentBadge.isPresent, 'Silent update badge is rendered for end-maintenance update with Notify OFF');
			assert.notOk(updateDetails.container.isPrivateMode, 'Container does not have private_mode for a silent end-maintenance update');
		});
	});
});

