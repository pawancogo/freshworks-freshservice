import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render, click, fillIn, findAll, waitFor, triggerEvent, triggerKeyEvent } from '@ember/test-helpers';

import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';

import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';

module('Integration | Component | ui-components/common-module/search-entities', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function() {
		this.server.loadFixtures('tickets');
	});

	async function renderComponent() {
		await render(hbs`
			<UiComponents::CommonModule::SearchEntities @entityConfig={{this.entityConfig}} as |data|>
				{{#each data.results as |result index|}}
					<div class="entity-row" id="entity-row-{{index}}" tabindex="0">
						<UiComponents::TippyTooltip @text={{t "fs.common.add"}}>
							<button id="entity-item-{{index}}-0" type="button" class="btn btn-icon btn-no-bg add-entity" aria-label={{t "fs.common.add"}}>
								{{svg-jar "add-entity" class="ember-svg size-15" role="presentation"}}
							</button>
						</UiComponents::TippyTooltip> 
						{{result.display_id}}
						{{result.subject}}
						{{result.requester_name}}
						{{result.created_at}}
					</div>
				{{/each}}
			</UiComponents::CommonModule::SearchEntities>
		`);
	}

	test('Should render search with endpoint and perform search', async function(assert) {
		this.set('entityConfig', {
			id: 'display_id',
			name: 'Id',
			url: 'search/tickets/filter/display_id',
			placeholder: 'fs.tickets.merge.placeholders.display_id',
			searchTerm: 'Sample'
		});

		await renderComponent();

		let input = document.querySelector('.entity-search-input');
		let navigate = ['ArrowDown', 'ArrowDown', 'ArrowUp', 'ArrowUp', 'ArrowLeft', 'ArrowLeft', 'ArrowRight', 'ArrowRight', 'Enter'];

		// search for entities
		click('input');
		await fillIn('input', 'Sample');
		await waitFor('.ember-basic-dropdown-content .entity-row', { timeout: 1000 });
		assert.equal(findAll('.entity-row').length, 7);
		navigate.forEach(key => triggerKeyEvent(input, 'keydown', key));
		triggerKeyEvent(input, 'keyup', 'Escape');
	});

	test('Should render search with endpoint and display no results', async function(assert) {

		this.set('entityConfig', {
			id: 'display_id',
			name: 'Id',
			url: 'search/tickets/filter/display_id',
			placeholder: 'fs.tickets.merge.placeholders.display_id',
			searchTerm: '2'
		});

		await renderComponent();

		// search for entities
		click('input');
		await fillIn('input', '2');
		await waitFor('.ember-basic-dropdown-content .no-results', { timeout: 1000 });
		assert.equal(findAll('.no-results').length, 1);
		assert.equal(findAll('.entity-row').length, 0);
		// clear search
		click('.search-clear');
		await triggerEvent('input', 'blur');
	});

	test ('Should open dropdown on click of the input and show placeholder', async function (assert) {

		this.set('entityConfig', {
			id: 'display_id',
			name: 'Id',
			url: 'search/tickets/filter/display_id',
			placeholder: 'fs.tickets.merge.placeholders.display_id',
			searchTerm: ''
		});

		await renderComponent();
		click('input');
		assert.equal(findAll('.type-to-search').length, 1);
	});

	test ('input box for dropdown is rendered with placeolder', async function (assert) {

		await renderComponent();
		assert.equal(findAll('.entity-search-input').length, 1)

	});


	test('Should throw 500 error when failed', async function(assert) {
		const errorFlash = spyFlashMessage('danger');
		this.set('entityConfig', {
			id: 'display_id',
			name: 'Id',
			url: 'search/tickets/filter/display_id',
			placeholder: 'fs.tickets.merge.placeholders.display_id',
			searchTerm: ''
		});
		await renderComponent();
		await fillIn('input', 'error');
		assert.ok(errorFlash.calledOnce);
	})

	test('Should reset search on escape key press', async function(assert) {

		this.set('entityConfig', {
			id: 'display_id',
			name: 'Id',
			url: 'search/tickets/filter/display_id',
			placeholder: 'fs.tickets.merge.placeholders.display_id',
			searchTerm: '12'
		});

		await renderComponent();

		// search for entities
		click('input');
		await fillIn('input', '12');
		await waitFor('.ember-basic-dropdown-content .entity-row', { timeout: 1000 });
		triggerKeyEvent(document.querySelector('.entity-search-input'), 'keydown', 'Escape');

		assert.equal(findAll('.entity-search-input').value, null);
		await triggerEvent('input', 'blur');
	});

	test('Should not show anything with empty search term', async function(assert) {

		this.set('entityConfig', {
			id: 'display_id',
			name: 'Id',
			url: 'search/tickets/filter/display_id',
			placeholder: 'fs.tickets.merge.placeholders.display_id',
			searchTerm: ''
		});

		await renderComponent();

		// search for entities
		click('input');
		await fillIn('input', '  ');
		assert.equal(findAll('.entity-row').length, 0);
	});
});
