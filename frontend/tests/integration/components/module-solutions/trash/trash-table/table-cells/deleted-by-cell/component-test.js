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
import Service from '@ember/service';

const TEST_USER = {
	privileges: ['manage_solutions']
};

const TEST_ACCOUNT = {
	features: []
};

const SELECTORS = {
	deletedByCell: '.ellipsis'
};

module('Integration | Component | module-solutions/trash/trash-table/table-cells/deleted-by-cell/component', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(function () {
		stubCurrentUser(TEST_USER);
		stubCurrentAccount(TEST_ACCOUNT);

		this.sinon = getSinonContext();

		// Stub agents-groups service
		class AgentsGroupsStub extends Service {
			isRunning = false;

			getAgent(id) {
				const agents = {
					1: { name: 'John Doe' },
					2: { name: 'Jane Smith' }
				};
				return agents[id] || null;
			}
		}

		this.owner.unregister('service:agents-groups');
		this.owner.register('service:agents-groups', AgentsGroupsStub);
	});

	hooks.after(function () {
		this.owner.destroy('service:current-account');
		this.sinon.restore();
	});

	test('[test-id: 61803561] Renders agent name from modified_by', async function (assert) {
		set(this, 'row', { id: 1, modified_by: 1 });

		await render(hbs`
			<ModuleSolutions::Trash::TrashTable::TableCells::DeletedByCell
				@row={{this.row}}
			/>
		`);

		assert.dom(SELECTORS.deletedByCell).hasText('John Doe', 'Agent name is displayed from agents service');
	});

	test('[test-id: 61803561] Shows dash when agent not found', async function (assert) {
		set(this, 'row', { id: 1, modified_by: 999 });

		await render(hbs`
			<ModuleSolutions::Trash::TrashTable::TableCells::DeletedByCell
				@row={{this.row}}
			/>
		`);

		assert.dom(SELECTORS.deletedByCell).hasText('-', 'Dash shown when agent is not found');
	});

	test('[test-id: 61803561] Shows dash when modified_by is null', async function (assert) {
		set(this, 'row', { id: 1 });

		await render(hbs`
			<ModuleSolutions::Trash::TrashTable::TableCells::DeletedByCell
				@row={{this.row}}
			/>
		`);

		assert.dom(SELECTORS.deletedByCell).hasText('-', 'Dash shown when modified_by is null');
	});

	test('[test-id: 61803561] Shows dash when agents service is running', async function (assert) {
		class AgentsGroupsLoadingStub extends Service {
			isRunning = true;

			getAgent() {
				return null;
			}
		}

		this.owner.unregister('service:agents-groups');
		this.owner.register('service:agents-groups', AgentsGroupsLoadingStub);

		set(this, 'row', { id: 1, modified_by: 1 });

		await render(hbs`
			<ModuleSolutions::Trash::TrashTable::TableCells::DeletedByCell
				@row={{this.row}}
			/>
		`);

		assert.dom(SELECTORS.deletedByCell).hasText('-', 'Dash shown when agents service is loading');
	});

	test('[test-id: 61803561] Should fall back to @value when row.modified_by is absent', async function (assert) {
		set(this, 'row', { id: 1 });

		await render(hbs`
			<ModuleSolutions::Trash::TrashTable::TableCells::DeletedByCell
				@row={{this.row}}
				@value={{2}}
			/>
		`);

		assert.dom(SELECTORS.deletedByCell).hasText('Jane Smith', 'Falls back to @value arg for agent lookup');
	});
});
