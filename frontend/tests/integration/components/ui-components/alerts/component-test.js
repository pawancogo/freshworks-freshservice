import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';

const DATA_TEST_ID = '[data-test-id="fs-alert-id"]';
const DATA_TEST_CLOSE_ID = '[data-test-id="fs-alert-close"]';

module('Integration | Component | ui-components | alerts', function (hooks) {
	setupRenderingTest(hooks);

	test('it should render the alert with default option when no type is passed', async function (assert) {
		// Act
		await render(hbs `<UiComponents::Alerts />`);

    // Assert
		assert
		.dom(DATA_TEST_ID)
		.hasClass('alert-error');
	});
	
	test('it should render the alert with option type warning', async function (assert) {
		// Act
		await render(hbs `<UiComponents::Alerts @type={{'warning'}}/>`);

    // Assert
		assert
		.dom(DATA_TEST_ID)
		.hasClass('alert-warning');
	});
	
	test('it should render the alert with option icon', async function (assert) {
		
		// Act
		await render(hbs `<UiComponents::Alerts @icon = {{'alert-orange'}}/>`);

    // Assert
		assert
		.dom('.alert-icon')
		.hasClass('icon-separator-error');
	});
	
	test('it should render the alert with option removable', async function (assert) {
	
		// Act
		await render(hbs `<UiComponents::Alerts @removable = {{'true'}}/>`);

    // Assert
		assert
		.dom(DATA_TEST_CLOSE_ID)
		.hasClass('btn-close');
	});

});
