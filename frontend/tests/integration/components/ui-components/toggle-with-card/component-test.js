import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import toggleWithCard from 'freshservice/tests/pages/components/ui-components/toggle-with-card';
import sinon from 'sinon';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';

module('Integration | Component | ui-components/toggle-with-card', function(hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(function() {
		this.intl = this.owner.lookup('service:intl');
		const option = {
			name: 'yes',
			checked: false,
			title: this.intl.t('fs.servicebot.test_groups.create_channel_title'),
			desc: this.intl.t('fs.servicebot.test_groups.create_channel_desc'),
		};
		this.option = option;
		this.isSelected = false;
		this.set('onToggleCardChange', (clickedOption) => {
			this.isSelected = this.option.name === clickedOption.name;
		});
	});

	async function renderComponent() {
		await render(hbs`
			<UiComponents::ToggleWithCard
				@option={{this.option}}
				@isSelected={{this.isSelected}} 
				@onToggleCardChange={{this.onToggleCardChange}} >

				<:additionalContent>
					<div data-test-id="additional-content"></div>
				</:additionalContent>
			</UiComponents::ToggleWithCard>
		`);
	}

	test('It renders component fields', async function(assert) {

		await renderComponent();
		assert.ok(toggleWithCard.toggleWrapper, 'Toggle wrapper is rendered');
		assert.ok(toggleWithCard.toggleWrapper.objectAt(0).toggleCard.titleDescription, 'Title description is rendered');
		assert.ok(toggleWithCard.toggleWrapper.objectAt(0).toggleCard.additionalContent, 'Additional content is rendered');
	});

	test('It toggles state when clicking the div wrapper', async function(assert) {

		await renderComponent();
		await toggleWithCard.toggleWrapper.objectAt(0).toggleCard.click();

		assert.true(this.isSelected, 'Toggle card is checked');
	});

	test('it toggles state and isselected is true when clicking the input directly', async function (assert) {
		await renderComponent();
		await toggleWithCard.toggleWrapper.objectAt(0).toggleCard.inputField.click();

		assert.ok(toggleWithCard.toggleWrapper.objectAt(0).toggleCard.inputField.isChecked, 'Toggle card is checked');
		assert.true(this.isSelected, 'onClickToggleCard should be called with option name');
	});

	test('it does NOT toggles state when callback function is not changing the isSelected value', async function(assert) {
		assert.expect(1);
		this.set('onToggleCardChange', sinon.spy());
	
		await renderComponent();
		await toggleWithCard.toggleWrapper.objectAt(0).toggleCard.inputField.click();
	
		assert.false(this.isSelected, 'isSelected value should be false');
	  });
});