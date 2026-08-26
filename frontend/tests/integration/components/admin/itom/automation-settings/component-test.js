import { module, skip, /*test*/ } from "qunit";
import { setupRenderingTest } from "ember-qunit";
import { render, waitFor } from "@ember/test-helpers";
import { hbs } from "ember-cli-htmlbars";
import { setupMirage } from "ember-cli-mirage/test-support";
import workspace from "freshservice/utils/workspace";
import sinon from "sinon";
import { setupSinonSandbox } from "freshservice/tests/lib/sinon-context";
import { setupTranslations } from "freshservice/tests/lib/intl";
import { stubFetch } from "freshservice/tests/lib/stub-fetch";
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import AUTOMATION_SETTINGS from "freshservice/mirage/fixtures/alert_automation_settings";
import AUTOMATED_GROUPING from "freshservice/mirage/fixtures/alert_intelligence";

import VIEW_ALERT_INTELLIGENCE from "freshservice/tests/pages/components/admin/itom/automation-settings";

const TEST_ACCOUNT = {
	features: ["alert_management", "display_alert_intelligence"],
	temp_features: ["alert_automation_settings"]
};

async function renderComponent() {
	await render(hbs`<Admin::Itom::AlertConfiguration::AutomationSettings />`);
}

module("Integration | Component | admin | automation-settings | view", function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.before(function () {
		sinon.stub(workspace, 'workspaceUrlPrefix').returns('');
	});

	hooks.after(function () {
		this.owner.destroy("service:current-account");
		workspace.workspaceUrlPrefix.restore();
	});

	skip("it should display the automation settings with both toggle enabled", async function (assert) {
		stubCurrentAccount(TEST_ACCOUNT);

		let fetchStub = stubFetch();
		fetchStub.withArgs('ams/alert-intelligence').returns(Promise.resolve(AUTOMATED_GROUPING[1]));
		fetchStub.withArgs('ams/alert-automation-settings').returns(Promise.resolve(AUTOMATION_SETTINGS[1]));

		await renderComponent();

		await waitFor('.grouping-item-title', { timeout: 1000 });

		assert.notOk(VIEW_ALERT_INTELLIGENCE.disabledChangePriority, "Change priority enabled as expected");
	});
});
