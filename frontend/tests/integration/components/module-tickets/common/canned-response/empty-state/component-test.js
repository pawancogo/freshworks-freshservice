import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';
import { set, setProperties } from '@ember/object';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";

import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import * as commonUtils from 'freshservice/utils/common';
import { URLS } from 'freshservice/constants/ticket';
import EmptyStatePage from 'freshservice/tests/pages/components/module-tickets/common/canned-response/empty-state'
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { GLOBAL_WORKSPACE_DISPLAY_ID, PRIMARY_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';

async function validateCannedResponseURL(assert, privilegedWS, currentWorkspaceId, urlWorkspaceId) {
	this.sinon.stub(commonUtils, "openUrl");
	stubCurrentUser({ userData: { privileged_workspaces: { manage_canned_responses: privilegedWS } } });
	setProperties(this, { currentWorkspaceId });

	await render(hbs`<ModuleTickets::Common::CannedResponse::EmptyState @workspaceId={{currentWorkspaceId}} />`);
	await EmptyStatePage.clickNewResponseButton();
	let url = `/ws/${urlWorkspaceId}${URLS.WORKSPACE_CANNED_RESPONSES_FOLDERS}`;
	assert.ok(commonUtils.openUrl.calledWith(url, 0, true));
}

module('Integration | Component | module-tickets | common | canned-response | empty-state', function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupSinonSandbox(hooks);
		setupTranslations(hooks);

		hooks.beforeEach(async function() {
				set(this, 'sinon', getSinonContext());
				stubCurrentUser({ userData: { privileged_workspaces: { manage_canned_responses: [8] } } });
		});

		hooks.afterEach(async function() {
			this.sinon.restore();
		});

		test('Should render component with initial elements', async function(assert) {
				await render(hbs`<ModuleTickets::Common::CannedResponse::EmptyState />`);

				assert.ok(EmptyStatePage.imageVisible);
				assert.ok(EmptyStatePage.descriptionVisible);
				assert.ok(EmptyStatePage.newResponseButtonVisible);
		});

		test('Should open canned response url page on new-response button click', async function(assert) {
				this.sinon.stub(commonUtils, "openUrl");
				await render(hbs`<ModuleTickets::Common::CannedResponse::EmptyState />`);

				await EmptyStatePage.clickNewResponseButton();

				assert.ok(commonUtils.openUrl.calledWith('/ws/2/admin/canned_responses/folders', 0, true));
		});

		test('When user has privilege for Global WS, canned url should be based on current workspace', async function(assert) {
			assert.expect(1);
			const privilegedWS = [1];
			const currentWorkspaceId = 3;
			const urlWorkspaceId = currentWorkspaceId;
			await validateCannedResponseURL.call(this, assert, privilegedWS, currentWorkspaceId, urlWorkspaceId);
		});

		test('When user has privilege for current WS alone, canned url should be based on current workspace', async function(assert) {
			assert.expect(1);
			const privilegedWS = [2, 4];
			const currentWorkspaceId = 4;
			const urlWorkspaceId = currentWorkspaceId;
			await validateCannedResponseURL.call(this, assert, privilegedWS, currentWorkspaceId, urlWorkspaceId);
		});

		test('When user has NO privilege for current WS, canned url should be based on Primary workspace', async function(assert) {
			assert.expect(1);
			const privilegedWS = [2, 3];
			const currentWorkspaceId = 4;
			const urlWorkspaceId = PRIMARY_WORKSPACE_DISPLAY_ID;
			await validateCannedResponseURL.call(this, assert, privilegedWS, currentWorkspaceId, urlWorkspaceId);
		});

		test('When users current workspace is Global WS, canned url should be based on Primary workspace', async function(assert) {
			assert.expect(1);
			const privilegedWS = [1];
			const currentWorkspaceId = GLOBAL_WORKSPACE_DISPLAY_ID;
			const urlWorkspaceId = PRIMARY_WORKSPACE_DISPLAY_ID;
			await validateCannedResponseURL.call(this, assert, privilegedWS, currentWorkspaceId, urlWorkspaceId);
		});
});
