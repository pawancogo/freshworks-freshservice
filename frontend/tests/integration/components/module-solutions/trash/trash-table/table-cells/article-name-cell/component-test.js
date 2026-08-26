import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { set } from '@ember/object';

const TEST_USER = {
	privileges: ['manage_solutions']
};

const TEST_ACCOUNT = {
	features: []
};

const SELECTORS = {
	articleLink: '[data-test-id="trash-goto-article-show-page"]',
	articleNameCell: '.article-name-cell'
};

module('Integration | Component | module-solutions/trash/trash-table/table-cells/article-name-cell/component', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(function () {
		stubCurrentUser(TEST_USER);
		stubCurrentAccount(TEST_ACCOUNT);

		this.sinon = getSinonContext();

		set(this, 'row', { id: 42, name: 'Test Article' });
		set(this, 'value', 'Test Article');
	});

	hooks.after(function () {
		this.owner.destroy('service:current-account');
		this.sinon.restore();
	});

	async function renderComponent() {
		await render(hbs`
			<ModuleSolutions::Trash::TrashTable::TableCells::ArticleNameCell
				@row={{this.row}}
				@value={{this.value}}
			/>
		`);
	}

	test('[test-id: 61803562] renders link to article when row has no url (internal article)', async function (assert) {
		set(this, 'row', { id: 42, name: 'Internal Article' });
		set(this, 'value', 'Internal Article');

		await renderComponent.call(this);

		assert.dom(SELECTORS.articleLink).exists('Link to article show page is rendered');
		assert.dom(SELECTORS.articleLink).hasAttribute('id', 'article-id-42', 'Link id includes row id');
		assert.dom(SELECTORS.articleNameCell).exists('Article name cell class is applied');
		assert.dom(SELECTORS.articleLink).includesText('Internal Article', 'Display value is shown');
	});

	test('[test-id: 61803562] renders span only when row has url (external article)', async function (assert) {
		set(this, 'row', { id: 99, name: 'External Article', url: 'https://example.com/article' });
		set(this, 'value', 'External Article');

		await renderComponent.call(this);

		assert.dom(SELECTORS.articleLink).doesNotExist('Link is not rendered for external article');
		assert.dom('.article-name-cell').doesNotExist('LinkTo with article-name-cell is not rendered');
		const span = this.element.querySelector('span');
		assert.ok(span, 'Span is rendered for external article');
		assert.dom(span).includesText('External Article', 'Display value is shown in span');
	});
});
