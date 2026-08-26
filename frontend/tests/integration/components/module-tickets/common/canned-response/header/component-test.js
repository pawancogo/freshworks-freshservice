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
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import ENV from 'freshservice/config/environment'
import HeaderPage from 'freshservice/tests/pages/components/module-tickets/common/canned-response/header'
import { GLOBAL_WORKSPACE_DISPLAY_ID, PRIMARY_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';

const MOCK_DATA = {
		workspaceIDs: [1, 2]
}

async function validateCannedResponseURL(assert, privilegedWS, currentWorkspaceId, urlWorkspaceId) {
	this.sinon.stub(commonUtils, "openUrl");
	stubCurrentUser({ userData: { privileged_workspaces: { manage_canned_responses: privilegedWS } } });
	setProperties(this, { canShowNewLink: true, currentWorkspaceId });

	await render(hbs`<ModuleTickets::Common::CannedResponse::Header @canShowNewLink={{canShowNewLink}} @workspaceId={{currentWorkspaceId}} />`);
	await HeaderPage.clickNewButton();
	let url = `/ws/${urlWorkspaceId}${URLS.WORKSPACE_CANNED_RESPONSES_FOLDERS}`;
	assert.ok(commonUtils.openUrl.calledWith(url, 0, true));
}

module('Integration | Component | module-tickets | common | canned-response | header', function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupSinonSandbox(hooks);
		setupTranslations(hooks);

		hooks.beforeEach(async function() {
				set(this, 'sinon', getSinonContext());
		});

		hooks.afterEach(async function() {
			this.sinon.restore();
		})

		test('Should render component with initial elements', async function(assert) {
				await render(hbs`<ModuleTickets::Common::CannedResponse::Header />`);

				assert.ok(HeaderPage.titleVisible);
				assert.notOk(HeaderPage.newBtnVisible);
		});

		test('Should show new button link', async function(assert) {
				setProperties(this, { canShowNewLink: true });

				await render(hbs`<ModuleTickets::Common::CannedResponse::Header @canShowNewLink={{canShowNewLink}} />`);

				assert.ok(HeaderPage.newBtnVisible);
		});

		test('Should open canned response url page on new button click', async function(assert) {
				stubCurrentAccount();
				stubCurrentUser({ userData: { privileged_workspaces: { manage_canned_responses: MOCK_DATA.workspaceIDs } } });
				this.sinon.stub(commonUtils, "openUrl");
				setProperties(this, { canShowNewLink: true });

				await render(hbs`<ModuleTickets::Common::CannedResponse::Header @canShowNewLink={{canShowNewLink}} />`);
				await HeaderPage.clickNewButton();

				assert.ok(commonUtils.openUrl.calledWith('/ws/2/admin/canned_responses/folders', 0, true));
		});

		test('Should open proper url for user with temp feature: "esm_enhancements", on new button click', async function(assert) {
				stubCurrentAccount();
				stubCurrentUser({ userData: { privileged_workspaces: { manage_canned_responses: MOCK_DATA.workspaceIDs } } });
				this.sinon.stub(commonUtils, "openUrl");

				setProperties(this, { canShowNewLink: true });

				await render(hbs`<ModuleTickets::Common::CannedResponse::Header @canShowNewLink={{canShowNewLink}} />`);

				await HeaderPage.clickNewButton();

				const url = `${ENV.workspacePath}${MOCK_DATA.workspaceIDs[1]}${URLS.WORKSPACE_CANNED_RESPONSES_FOLDERS}`;
				assert.ok(commonUtils.openUrl.calledWith(url, 0, true));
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
