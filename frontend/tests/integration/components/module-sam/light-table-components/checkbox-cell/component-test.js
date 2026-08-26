import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import hbs from 'htmlbars-inline-precompile';
import sinon from 'sinon';

import samList from 'freshservice/tests/pages/components/module-sam/sam-list';

module('Integration | Component | module-sam | light-table-components | checkbox', function(hooks) {
	setupRenderingTest(hooks);

	test('it should call tableActions.selectRow funciton with the row details when clicked', async function(assert) {
		// Arrange
		let spy = sinon.spy();

		this.set('row', {
			id: 1,
			hasAccess: true
		});

		this.set('tableActions', {
			selectRow: spy
		});

		// Act
		await render(hbs`<ModuleSam::LightTableComponents::CheckboxCell
			@row = {{row}}
			@tableActions = {{tableActions}}
		/>`);

		await samList.selectInput();

		assert.ok(spy.calledWith(this.row));

	});
});
