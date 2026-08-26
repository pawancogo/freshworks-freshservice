import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { setProperties } from '@ember/object';
import { t } from 'ember-intl/test-support';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from "ember-cli-mirage/test-support";

import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { createMirageEmbedsList } from 'freshservice/tests/integration/helpers/status-page/embed';
import embedsListPageObject from 'freshservice/tests/pages/components/admin/status-page/embeds/list';
import embedsDeletePageObject from 'freshservice/tests/pages/components/admin/status-page/embeds/delete';
import { EMBEDS_CONFIG } from 'freshservice/constants/admin/status-page/embeds/index';

const STUB_ACCOUNT = {
	isSingleWsMode: false,
	currentWorkspaceId: 1,
	full_domain: 'test/example.com'
};

module('Integration | Component | admin/status-page/embeds/list', function(hooks) {
  setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function () {
		this.store = this.owner.lookup('service:store');
		stubCurrentAccount(STUB_ACCOUNT);

		const sinon = getSinonContext();

		const statusPageMR = this.server.create('status-page');
		const statusPage = await this.store.find('status-page', statusPageMR.id);
		const agentsGroups = this.owner.lookup('service:agents-groups');
		await agentsGroups.taskInstance;

		setProperties(this, {
			statusPage,
			sinon
		});
	});

	hooks.after(function () {
		this.owner.destroy('service:store');
	});

	const renderWidgetsComponent = async () => {
		await render(hbs`
    <Admin::StatusPage::Embeds::List
			@statusPage={{this.statusPage}}
			@type="widget"
		/>
    `);
	}
	const renderBadgesComponent = async () => {
		await render(hbs`
    <Admin::StatusPage::Embeds::List
			@statusPage={{this.statusPage}}
			@type="badge"
		/>
    `);
	}

	async function deleteAction(assert, embedType) {
		const embedsList = embedsListPageObject.list;

		assert.equal(embedsList.length, 2,  `2 ${embedType} are listed`);

		const embedOptions = embedsList.objectAt(0).options;
		await embedOptions.trigger.click();
		await embedOptions.deleteButton.click();

		const deleteModal = embedsDeletePageObject.deleteModal;

		assert.true(deleteModal.alertBanner.isVisible, 'Alert banner is visible');
		assert.true(deleteModal.heading.isVisible, 'Heading is visible');
		assert.true(deleteModal.text.isVisible, 'Content is visible');

		await deleteModal.deleteBtn.click();

		assert.equal(embedsList.length, 1,  `1 ${embedType} is listed`);
	}

  test('it renders badges list', async function(assert) {
		const badgesMR = createMirageEmbedsList.call(this, 'status-page/badge', 2);
		await renderBadgesComponent();
		const embedsList = embedsListPageObject.list;
		assert.expect(13);
		assert.equal(embedsListPageObject.newLink.text, t('fs.status_page.status_embeds.badge.new'), 'renders new badge link');
		assert.ok(embedsListPageObject.newLink.icon.isPresent, 'renders new badge link icon');
		assert.equal(embedsList.length, 2);
		embedsList.forEach(async (embed,index) => {
			assert.equal(embed.name.text, badgesMR[index].name, 'renders badges name');
			// assert.equal(embed.createdDetails.text, `${t('fs.common.created')} ${t('fs.common.by')} -- ${t('fs.common.at')} ${badgesMR[index].updatedAtDate}`, 'renders created details');

			assert.ok(embed.options.isPresent, 'renders badge options');
			await embed.options.trigger.click();
			assert.equal(embed.options.editLink.text, t('fs.common.edit'), 'renders badge edit link option');
			assert.equal(embed.options.deleteButton.text, t('fs.common.delete'), 'renders badge delete button');

			assert.equal(embed.copyCode.text, t('fs.common.copy_code'), 'renders copy code button');
		});
  });

	test('it renders widgets list', async function(assert) {
		const widgetsMR = createMirageEmbedsList.call(this, 'status-page/widget', 2);
		await renderWidgetsComponent();
		const embedsList = embedsListPageObject.list;
		assert.expect(13);
		assert.equal(embedsListPageObject.newLink.text, t('fs.status_page.status_embeds.widget.new'), 'renders new widget link');
		assert.ok(embedsListPageObject.newLink.icon.isPresent, 'renders new widget link icon');
		assert.equal(embedsList.length, 2);
		embedsList.forEach(async (embed,index) => {
			assert.equal(embed.name.text, widgetsMR[index].name, 'renders widgets name');

			assert.ok(embed.options.isPresent, 'renders widget options');
			await embed.options.trigger.click();
			assert.equal(embed.options.editLink.text, t('fs.common.edit'), 'renders widget edit link option');
			assert.equal(embed.options.deleteButton.text, t('fs.common.delete'), 'renders widget delete button');

			assert.equal(embed.copyCode.text, t('fs.common.copy_code'), 'renders copy code button');
		});
  });

	test('it disables new link after max embeds are present in the list', async function(assert) {
		const maxWidgetsLen = EMBEDS_CONFIG.widget.maxLimit;
		createMirageEmbedsList.call(this, 'status-page/widget', maxWidgetsLen);
		await renderWidgetsComponent();
		assert.ok(embedsListPageObject.newLinkDisabled.isPresent, 'renders disabled new link');
  });

	test('it renders empty state of widgets', async function(assert) {
		this.server.returnEmptyResponse = true;
		const config = EMBEDS_CONFIG.widget
		await renderWidgetsComponent();
		assert.equal(embedsListPageObject.emptyState.message.text, t(config.emptyStateMessage), 'renders empty state message');
		assert.equal(embedsListPageObject.emptyState.image.url, config.emptyStateImagePath, 'renders empty state image');
		assert.equal(embedsListPageObject.emptyState.newLink.text, t(config.newLinkTextKey), 'renders new link');
  });

	test('it renders empty state of badges', async function(assert) {
		this.server.returnEmptyResponse = true;
		const config = EMBEDS_CONFIG.badge
		await renderBadgesComponent();
		assert.equal(embedsListPageObject.emptyState.message.text, t(config.emptyStateMessage), 'renders empty state message');
		assert.equal(embedsListPageObject.emptyState.image.url, config.emptyStateImagePath, 'renders empty state image');
		assert.equal(embedsListPageObject.emptyState.newLink.text, t(config.newLinkTextKey), 'renders new link');
  });

	test('it routes to status page index page if list api gives error', async function(assert) {
		this.server.networkError = true;
		const dangerFlashMessage = spyFlashMessage('danger');

		const router = this.owner.lookup('service:router');
		this.sinon.stub(router, 'transitionTo');

		await renderWidgetsComponent();

		assert.ok(dangerFlashMessage.calledOnceWithExactly(t('fs.errors.something_went_wrong')), 'list api gives error as response');
		assert.ok(router.transitionTo.calledWithMatch('admin.status-pages.show.manage-config'), 'tab route is working correctly');
  });

	test('delete badge works', async function(assert) {
		assert.expect(5);
		createMirageEmbedsList.call(this, 'status-page/badge', 2);
		await renderBadgesComponent();
		deleteAction.call(this, assert, 'badge');
  });

	test('delete widget works', async function(assert) {
		assert.expect(5);
		createMirageEmbedsList.call(this, 'status-page/widget', 2);
		await renderWidgetsComponent();
		deleteAction.call(this, assert, 'widget');
  });

	test('it throws error on embed delete', async function(assert) {
		const dangerFlashMessage = spyFlashMessage('danger');
		createMirageEmbedsList.call(this, 'status-page/widget', 2);
		await renderWidgetsComponent();

		this.server.networkError = true;
		const embedOptions = embedsListPageObject.list.objectAt(0).options;
		await embedOptions.trigger.click();
		await embedOptions.deleteButton.click();
		await embedsDeletePageObject.deleteModal.deleteBtn.click();

		assert.ok(dangerFlashMessage.calledOnceWithExactly(t('fs.errors.something_went_wrong')), 'Delete api gives error as response');
  });
});
