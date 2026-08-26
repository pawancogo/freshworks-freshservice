import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { setProperties } from '@ember/object';
import { setupMirage } from "ember-cli-mirage/test-support";
import { hbs } from 'ember-cli-htmlbars';
import { t } from 'ember-intl/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import MANAGE_STATUS_PAGE from 'freshservice/tests/pages/components/admin/status-page/manage';

const STUB_ACCOUNT = {
	isSingleWsMode: false,
	currentWorkspaceId: 1
}

const unTranslatedKeys = {
	titleContent: 'fs.status_page.manage'
}

async function renderStatusPage(self) {
	self.server.createList("status-page", 1)
	const model = await self.store.findAll('status-page');
	self.model = model.firstObject;

	//render component
	await render(hbs`<Admin::StatusPage::Manage @model={{this.model}}/>`);
}

module('Integration | Component | admin | status-page | manage', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function () {

		stubCurrentAccount(STUB_ACCOUNT);

		setProperties(this, {
			store: this.owner.lookup('service:store'),
			currentAccount: this.owner.lookup('service:current-account')
		});
	});

	hooks.after(function () {
		this.owner.destroy("service:current-account");
		this.owner.destroy('service:store');
	});

	test('it renders manage status page with title and tabs', async function (assert) {
		await renderStatusPage(this);

		// assert if default values are rendered
		assert.equal(MANAGE_STATUS_PAGE.manage.header.title.text, t(unTranslatedKeys.titleContent), "Manage Statuspage title is rendered successfully");
	});
});
