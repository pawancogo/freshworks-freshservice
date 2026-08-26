import { module, test } from 'qunit';
import { triggerKeyDown } from 'ember-keyboard';
import { visit, waitFor, currentURL, settled, click } from '@ember/test-helpers';

import { setupApplicationTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';

import safeVisit from 'freshservice/tests/lib/safe-visit';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { setupFroalaEditor } from 'freshservice/tests/lib/test-helpers/setup-froala-editor';

import FormUtils from 'freshservice/tests/pages/components/utils/form-fields';

import workspaceListData from 'freshservice/mirage/fixtures/workspaces/list';
import NOTIFICATIONS from 'freshservice/tests/data/mock-rts-notifications-for-entity-details';

// Pages
import RTS from 'freshservice/tests/pages/components/app-components/tcpr-common/auto-refresh';
import NotePage from 'freshservice/tests/pages/components/ui-components/common-module/tabs/notes';
import TaskPage from 'freshservice/tests/pages/components/ui-components/common-module/tabs/tasks';
import EditFormObject from 'freshservice/tests/pages/components/module-changes/details/edit-form';
import PropertyFormConfig from 'freshservice/tests/pages/components/module-changes/details/property-form';

const USER_PRIVILEGES = [
	'create_changes',
	'edit_changes',
	'view_changes',
	'delete_changes',
	'view_time_entries',
	'manage_change_tasks'
];

const TEST_USER = {
	preferences: { shortcuts_enabled: true },
	scopes: ['all_changes'],
	scoped_privileges: { 0: USER_PRIVILEGES, 1: [], 2: [], 3: [] },
	privileges: USER_PRIVILEGES,
	language: 'en',
};

const TEST_ACCOUNT = {
	features: ['itil_modules'],
};

const TEST_USER_WITHOUT_PRIV = {
	privileges: [],
};

module('Acceptance | module-changes/details', function (hooks) {
	setupApplicationTest(hooks);
	setupMirage(hooks);
	setupFroalaEditor(hooks);

	hooks.beforeEach(function () {
		this.store = this.owner.lookup('service:store');

		this.server.loadFixtures('requesters');
		this.server.loadFixtures('agentsGroups');
		this.server.loadFixtures('changes');

		stubCurrentUser(TEST_USER);
		stubCurrentAccount(TEST_ACCOUNT);
	});

	test('Visit change details page and perform refresh action on RTS notification', async function (assert) {
		await visit('/changes/1');

		const rtsSetup = this.owner.lookup('service:sockets.tcpr-details-rts-setup');
		rtsSetup.rtsHandler.autoRefreshMessageHandler(NOTIFICATIONS['workspace_agent_group_update']);

		await waitFor('.notification-container');
		await assert.ok(RTS.notificationVisible);
		await RTS.refreshPage();
		await assert.notOk(RTS.notificationVisible);
	});

	test('Visit change details page and perform refresh action on RTS notification if RTS Instances are already present from new change page', async function (assert) {
		const rtsSetup = this.owner.lookup('service:sockets.tcpr-details-rts-setup');
		rtsSetup.initializeRTSConnection('1', {
			reuseInstanceIfExisting: true,
			moduleName: 'change'
		});

		await visit('/changes/1');

		rtsSetup.rtsHandler.autoRefreshMessageHandler(NOTIFICATIONS['workspace_agent_group_update']);

		await waitFor('.notification-container');
		await assert.ok(RTS.notificationVisible);
	});

	test('Should open new note modal via shortcut', async function (assert) {
		await visit('/changes/1');
		await triggerKeyDown('n');
		await waitFor('.note-form-modal');

		assert.ok(NotePage.modalExists);
	});

	test('Should open new task modal via shortcut', async function (assert) {
		await visit('/changes/1');
		await triggerKeyDown('t');
		await waitFor('.task-modal');

		assert.ok(TaskPage.modalExists);
	});

	test('visiting ember change details page should redirect to dashboard if view_change privilege is not present', async function (assert) {
		stubCurrentUser(TEST_USER_WITHOUT_PRIV);
		await visit(`/changes/1`);

		assert.equal(
			currentURL(),
			'/dashboard/default',
			'Auto-redirected to the dashboard when landing in problem list page'
		);
	});

	/**
	 * This test case is explicitly added after a prod bug fix: https://freshworks.freshrelease.com/ws/FS/tasks/FS-161871
	 *
	 * Bug use case: When attachment in edit form is mandated by BR & with attachment already present in the edit form,
	 * when clicking Update btn, the form shows 'Attachment is required' error msg until an attachment is added/removed.
	 */
	test('Test mandate attachment BR case in edit form', async function (assert) {
		assert.expect(3 + 3);

		// Prep test data
		const TEST_ACCOUNT_1 = {
			features: ['itil_modules', 'business_rules'],
			temp_features: [],
			isSingleWsMode: false,
			isMultiWorkspaceMode: true,
		};
		stubCurrentAccount(TEST_ACCOUNT_1);
		this.store.pushPayload({ workspace: workspaceListData.workspaces });

		// Prep BR to mandate attachment
		this.server.create('business-rule', 'forChangeModule', 'forEditForm', 'asReversible', {
			workspace_id: 23,
			condition_data: { all: null },
			action_data: { action: [{ name: ['attachment_ids'], property: 'mandate' }] }
		});

		await visit('/changes/2');

		// Open edit modal, check attachment is mandatory & has attachments already and try form save
		const performChecks = async (tag) => {
			await EditFormObject.triggerEdit();

			assert.true(EditFormObject.isAttachmentMandatory, `${tag}: Attachment is mandatory as per BR`);
			assert.true(EditFormObject.attachments.length > 0, 'Attachment is already present in the form');

			await EditFormObject.fillDescription('Updated text'); // dummy change to enable update btn
			await EditFormObject.update();

			assert.false(EditFormObject.isFormOpen, 'Edit form update succeeded and modal is closed now');
		};

		await performChecks('[OpenEditForm]'); // 1. Initial check
		await performChecks('[ReOpenEditForm]'); // 2. Re-do once more
	});

	test('Lifecycle backend error navigation cases', async function(assert) {
		const LIFECYCLE_ERROR =  [{
			"code": "violated_change_lifecycle",
			"description": {
				"itil_tasks::status": "Complete pending tasks to update status.",
				"change_window": "Maintenance Window can't be blank",
				"description": "Description can't be blank",
				"change_reason": "Reason for Change can't be blank"
			},
			"message": "Change lifecycle violated"
		}];

		this.server.put('/api/_/changes/:id', { errors: LIFECYCLE_ERROR }, 400);

		// Prep test data
		const TEST_ACCOUNT_1 = {
			features: ['itil_modules', 'business_rules'],
			isSingleWsMode: false,
			isMultiWorkspaceMode: true,
		};
		stubCurrentAccount(TEST_ACCOUNT_1);
		this.store.pushPayload({ workspace: workspaceListData.workspaces });

		await visit(`/changes/5`);

		await FormUtils.selectSingle('status', 1);  // update any field

		// update property fields
		await PropertyFormConfig.update();

		await settled();

		assert.dom('.toaster__message').exists();

		let errorLinks = document.querySelectorAll('.toaster__message button.hyperlink-btn');
		errorLinks.forEach(async(link) => {
			await click(link);
		})
	});

	test('Loading a non background tab should not add interactivity beacon for the tab which is loaded in background', async function (assert) {
		// Details tab is loaded in background in change details page, hence loading non background loaded tab notes
		await visit('/changes/1?current_tab=notes');

		assert.dom('[data-test-id="panel_notes"] [data-test-id="interactivity-beacon"]').exists({count: 1}, 'Interactivity beacon is present for notes tab');
		assert.dom('[data-test-id="panel_details"] .change-details-description-wrapper').exists('Details tab is loaded in background, when the current tab is Notes');
		assert.dom('[data-test-id="panel_details"] [data-test-id="interactivity-beacon"]').doesNotExist('Interactivity beacon is not present for details tab');
	});
});
