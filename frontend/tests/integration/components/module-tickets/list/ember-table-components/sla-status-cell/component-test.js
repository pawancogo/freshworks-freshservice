import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';
import { get, set, setProperties } from '@ember/object';

import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import moment from 'moment';

import TableCells from 'freshservice/tests/pages/components/ui-components/ember-table-wrapper/column-cells';

module(
	'Integration | Component | module-tickets/list/ember-table-components/sla-status-cell',
	function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupTranslations(hooks);

		hooks.beforeEach(function () {
			this.store = this.owner.lookup('service:store');
			this.server.create('ticket', {
				id: 12,
				due_by: moment().subtract(2, 'years').format(),
				status: 2,
			});
			set(this, 'moduleFields', this.owner.lookup('service:module-fields'));
		});

		test('Should render cell with data', async function (assert) {
			await get(this, 'moduleFields').fetchModuleFields.perform('ticket');

			setProperties(this, {
				row: await this.store.findRecord('ticket', 12),
				options: {
					isComponentDataLoading: false,
				},
			});

			await render(hbs`<ModuleTickets::List::EmberTableComponents::SlaStatusCell 
			  @row={{this.row}}
			  @options={{this.options}} />
      `);
      
			assert.equal(
				TableCells.slaStatusCellText,
				this.intl.t('fs.tickets.sla_status.already_overdue', {
					time_words: '2 years', // as per mocked ticket's due by diff & this will never change as the mocked date is dynamic(=now - 2 yrs)
				})
			);
		});
	}
);
