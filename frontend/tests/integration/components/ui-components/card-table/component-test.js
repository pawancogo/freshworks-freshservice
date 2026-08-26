import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { setProperties } from '@ember/object';
import { render } from '@ember/test-helpers';

// stubs & setups
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';

import CardTable from 'freshservice/tests/pages/components/ui-components/card-table/card-table';

async function renderComponent() {
	await render(hbs`
		<UiComponents::CardTable
			@columns={{this.columns}}
			@rows={{this.rows}}
		/>
	`);
}

module('Integration | Component | ui-components/card-table', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	test('it renders the table with correct columns and rows', async function (assert) {
		setProperties(this, {
			columns: [
				{ label: 'Name', width: '220px', valuePath: 'name' },
				{ label: 'Email', valuePath: 'email' },
				{ label: 'Location', valuePath: 'location' }
			],
			rows: [
				{ name: 'John Doe', email: 'john.doe@example.com', location: 'New York' },
				{ name: 'Jane Smith', email: 'jane.smith@example.com', location: 'Los Angeles' }
			]
		});

		await renderComponent();
		assert.ok(CardTable.cardTable, 'Card table is visible');
		assert.equal(CardTable.rows.length, 2, 'Correct number of rows are rendered');
		assert.ok(CardTable.rows[0].cells[0].style.includes('width: 220px'), 'Correct column width is applied');

	});
});
