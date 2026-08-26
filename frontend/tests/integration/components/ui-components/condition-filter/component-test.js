import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import hbs from 'htmlbars-inline-precompile';
import page from 'freshservice/tests/pages/components/ui-components/condition-filter';
import ticketsFields from 'freshservice/mirage/fixtures/workspaces/filter-fields/tickets';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { selectChoose } from 'ember-power-select/test-support/helpers'
import { setupMirage } from 'ember-cli-mirage/test-support';
import { A } from '@ember/array';

module('Integration | Component | UI Components | Condition Filter', function(hooks) {
    setupRenderingTest(hooks);
    setupMirage(hooks);
    setupTranslations(hooks);
    setupSinonSandbox(hooks);

    hooks.beforeEach(function() {
        this.setProperties({
                object: { fields: A([]), conditionType: 'all' },
                choices: ticketsFields
        });
    });

    test('Should renders radio button, add/delete row and show the autocomplete fields', async function(assert) {
        await render(hbs`
        <UiComponents::ConditionFilter
            @object={{this.object}}
            @choices={{this.choices}}
						@module="ticket"
						@isNested={{true}}
        />
        `);

        assert.equal(page.radios.length, 2, 'Renders two radio options');
        await page.addButton();
        assert.equal(page.conditionRows.length, 1, 'Adds a new condition row');
        await selectChoose(page.parentFieldSelector, 'Ticket Forms');
        await selectChoose(page.fieldSelector, 'Agent');
        await selectChoose(page.conditionSelector, 'is');
        assert.true(page.isValFieldVisible, 'Auto-complete field is visible after selecting condition');

        await page.deleteConditionRow();
        assert.equal(page.conditionRows.length, 0, 'Deletes a condition row');

        await page.addButton();
        await selectChoose(page.parentFieldSelector, 'Ticket Forms');
        await selectChoose(page.fieldSelector, 'loc lookup');
        await selectChoose(page.conditionSelector, 'is');
        assert.true(page.isValFieldVisible, 'Custom lookup field is visible after selecting condition');
    });

    test('Should show the correct condition choices based on field type', async function(assert) {
        this.set('object', {
            fields: A([{selectedParentField: ticketsFields[0]}]),
            conditionType: 'all'
        });

        await render(hbs`
            <UiComponents::ConditionFilter
                @object={{this.object}}
                @choices={{this.choices}}
								@module="ticket"
								@isNested={{true}}
            />
        `);
        await selectChoose(page.fieldSelector, 'Source');
        await selectChoose(page.conditionSelector, 'is');
        assert.true(page.isValFieldVisible, 'Dropdown field is visible for custom lookup field');
    });
});
