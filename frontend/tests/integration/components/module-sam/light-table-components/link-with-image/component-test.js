import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import hbs from 'htmlbars-inline-precompile';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import sinon from 'sinon';

import samList from 'freshservice/tests/pages/components/module-sam/sam-list';

const APP_NAME = 'freshservice';
const APP_INITIAL = 'F';

module('Integration | Component | module-sam | light-table-components | link-with-image ', function(hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);

	test('it should render dash content when there is no data', async function(assert) {
		// Arrange
		let spy = sinon.spy();

		this.set('tableActions', {
			cellClick: spy
		});

		// Act
		await render(hbs`<ModuleSam::LightTableComponents::linkWithImage
			@tableActions = {{tableActions}}
		/>`);

		// Assert
		assert.ok(spy.notCalled);
		assert.equal(this.element.textContent.trim(), '-');
	});

	test('it should display the the link with generated image when value is present', async function(assert) {
		// Arrange
		let spy = sinon.spy();

		this.set('value', APP_NAME);
		this.set('column', {})

		this.set('tableActions', {
			cellClick: spy
		});

		// Act
		await render(hbs`<ModuleSam::LightTableComponents::linkWithImage
			@value = {{this.value}}
			@tableActions = {{tableActions}}
			@column = {{column}}
		/>`);

		// Assert
		assert.ok(spy.notCalled);
		assert.equal(samList.avatarInitialText, APP_INITIAL);
		assert.equal(samList.nameWithImageText, APP_NAME);
	});

	test('it should call the cellClick function with row and column details when clicked', async function(assert) {
		// Arrange
		let spy = sinon.spy();

		this.set('value', APP_NAME);

		this.set('row', {
			id: 1,
			hasAccess: true
		});

		this.set('column', {
			name: 'col-name'
		});

		this.set('tableActions', {
			cellClick: spy
		});

		// Act
		await render(hbs`<ModuleSam::LightTableComponents::linkWithImage
			@value={{this.value}}
			@tableActions = {{tableActions}}
			@row = {{row}}
			@column = {{column}}
		/>`);

		await samList.clickDataTableLink();

		assert.ok(spy.calledWith(this.column, this.row));

	});

});
