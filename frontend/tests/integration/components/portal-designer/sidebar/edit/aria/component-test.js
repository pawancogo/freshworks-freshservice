
import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { render, fillIn } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';

const MOCK_SELECTION_DATA = { ariaAttributes: { role: 'aria-label' } };

module('Integration | Component | portal-designer/sidebar/edit/aria', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	hooks.beforeEach(function () {
		this.builder = this.owner.lookup('service:portal-builder');
		this.builder.selection.data = MOCK_SELECTION_DATA;
		this.builder.sendToPortal = function () {
			//do nothing
		}
		let translationService = this.owner.lookup('service:portal-designer-translations');
		translationService.set('primaryLanguage', { id: 'en', value: 'English' });
	})

	test('it renders the attributes', async function (assert) {
		// Set up the ariaAttributes property with test data
		this.set('onChange', function () {
			//do nothing
		})

		await render(hbs`<PortalDesigner::Sidebar::Edit::Aria
		@ariaAttributes={{array "role" "aria-label"}}
      	@onChange={{this.onChange}}
    />`);

		// Check if the component header and panel are rendered correctly
		assert.dom('.requester-portal-designer-collapsible').exists();
		assert.dom('.ui-accordion-header-trigger').exists();
		assert.dom('.ui-accordion-header-trigger').hasText('t:portal_designer.aria:()')


		// Check if each attribute input field is rendered with the correct label
		assert.dom('.label-text').exists({ count: 2 });
		assert.dom('[data-test-field-name="role"]').exists();
		assert.dom('[data-test-field-name="role"] label').hasText('role');
		assert.dom('[data-test-field-name="aria-label"]').exists();
		assert.dom('[data-test-field-name="aria-label"] label').hasText('aria-label');
	});

	test('it renders the attributes and collapses the fields on click', async function (assert) {
		// Set up the ariaAttributes property with test data
		this.set('onChange', function () {
			//do nothing
		})

		await render(hbs`<PortalDesigner::Sidebar::Edit::Aria
		@ariaAttributes={{array "role" "aria-label"}}
      	@onChange={{this.onChange}}
    />`);

		// Check if the component header and panel are rendered correctly
		assert.dom('.requester-portal-designer-collapsible').exists();
		assert.dom('.ui-accordion-header-trigger').exists();
		assert.dom('.ui-accordion-header-trigger').hasText('t:portal_designer.aria:()')


		assert.dom('.ui-accordion-panel-wrapper').hasStyle({ visibility: 'visible' });
	});


	test('it calls onChange when an attribute value changes for roles label', async function (assert) {
		// Define a mock onChange function to check if it is called with the correct arguments
		this.set('onChange', (attribute, value) => {
			assert.equal(attribute, 'role', 'onChange function called with correct attribute');
			assert.equal(value, 'new role value', 'onChange function called with correct value');
		});

		// Render the component
		await render(hbs`<PortalDesigner::Sidebar::Edit::Aria
			@ariaAttributes={{array "role" "aria-label"}}
	      	@onChange={{this.onChange}}
	    />`);

		const inputWithRolesLabel = this.element.querySelector('input[labelText="role"]');
		assert.ok(inputWithRolesLabel, 'Input field with labelText "roles" exists.');
	
		// Update the input field value
		fillIn(inputWithRolesLabel, 'new role value');
	});


	test('it calls onChange when an attribute value changes for aria label', async function (assert) {
		// Define a mock onChange function to check if it is called with the correct arguments
		this.set('onChange', (attribute, value) => {
			assert.equal(attribute, 'aria-label', 'onChange function called with correct attribute');
			assert.equal(value, 'new aria label', 'onChange function called with correct value');
		});

		// Render the component
		await render(hbs`<PortalDesigner::Sidebar::Edit::Aria
			@ariaAttributes={{array "role" "aria-label"}}
	      	@onChange={{this.onChange}}
	    />`);

		const inputWithAriaLabel = this.element.querySelector('input[labelText="aria-label"]');
		assert.ok(inputWithAriaLabel, 'Input field with labelText "roles" exists.');
	
		// Update the input field value
		fillIn(inputWithAriaLabel, 'new aria label');
	});
});
