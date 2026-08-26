import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { hbs } from 'ember-cli-htmlbars';

import { set } from '@ember/object';
import { render, waitFor, fillIn, click, settled } from '@ember/test-helpers';

import { setupSinonSandbox, getSinonContext } from "freshservice/tests/lib/sinon-context";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupFroalaEditor } from 'freshservice/tests/lib/test-helpers/setup-froala-editor';

module('Integration | Component | module-changes/new/planning-fields', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupFroalaEditor(hooks);
	setupTranslations(hooks);

	this.renderComponent = async () => {
		await render(hbs `
			{{!-- template-lint-disable block-indentation --}}
			<ModuleChanges::New::PlanningFields
				@model={{this.model}}
				@onUpdate={{this.onUpdate}}
			/>
		`)
	}

	this.openPlanningFieldAndFillValue = async (assert, fieldName, value) => {
		const selector = `[data-test-id="${fieldName}"]`;

		await click(`${selector} .planning-field-empty`);
		await waitFor(`${selector} .froala-editor-container`, { timeout: 500 });
		assert.dom(`${selector} .froala-editor-container .fr-element`).exists(`${fieldName} planning field is opened`);

		if (value) {
			await fillIn(`${selector} .froala-editor-container .fr-element`, value);
			assert.dom(`${selector} .froala-editor-container .fr-element`).hasText(value, `${fieldName} planning field has value set`);
		}
	}

	hooks.beforeEach(async function () {
		this.sinon = getSinonContext();

		this.store = this.owner.lookup('service:store');
		this.moduleFieldsService = this.owner.lookup('service:module-fields');

		this.server.fieldsConfig = { renderCustomFields: true };

		let createdModel = this.server.create('change');
		this.model = await this.store.findRecord('change', createdModel.id);
		this.onUpdate = this.sinon.spy();

		let changeFormFields = await this.store.findAll('change-form-field');
		set(this.moduleFieldsService, 'changeFormFields', changeFormFields);
	});

	hooks.afterEach(function() {
		this.store.unloadAll('change');
		this.store.unloadAll('change-planning-field');
		this.owner.destroy('service:module-fields');
		this.owner.destroy('service:store');
	});

	// 1.
	test('Should render default and custom planning fields', async function(assert) {		
		await this.renderComponent();

		// 4 default (field_type) = default_change_reason, default_change_impact, default_change_plan, default_backout_plan
		// 3 custom (field-type) = planning_field

		assert.dom('.planning-fields-container .planning-field').exists({ count: 4+2 }, '4 default planning fields & 2 custom planning field exists');
	});

	// 2.
	test('Should be able to set values for planning fields', async function(assert) {
		await this.renderComponent();

		// 6 fields, 7 asserts in each
		assert.expect(7 * 6);

		// Names referred from `frontend/mirage/fixtures/change-form-fields.js`
		// & `cf_` prefixed in names for custom planning fields (as per serializers/change-form-field.js)
		// and the same name is used for DOM data-test-id
		const planningFields = [
			'change_reason', 'change_impact', 'change_plan', 'backout_plan',
			'cf_cfp_custom_planning_field_1', 'cf_cfp_custom_planning_field_2'
		];

		for (let i = 0; i < planningFields.length; i++) {
			let planningFieldName = planningFields[i];

			// Assert(2) filled values are set
			await this.openPlanningFieldAndFillValue(assert, planningFieldName, planningFieldName);

			// Inspect callback params
			let callbackArgs = this.onUpdate.args[i];
			let [{fieldState}, safeStringName] = callbackArgs;
			let { editable, hidden, required, inValid } = fieldState;

			// 1. Field name
			assert.equal(safeStringName.string, planningFieldName,
				`onUpdate callback was called with field name '${planningFieldName}', as expected`);

			// 2. Field state object - default states
			assert.true(editable, `Callback field state (default) : editable=${editable}`);
			assert.false(hidden, `Callback field state (default) : hidden=${hidden}`);
			assert.false(required, `Callback field state (default) : required=${required}`);
			assert.false(inValid, `Callback field state (default) : inValid=${inValid}`);
		}
	});

	// 3.
	test('Should be able to close the planning field editor on click of another planning field if value is not set', async function(assert) {
		await this.renderComponent();
		assert.expect(2+1);

		// Click on change reason planning field and assert wether editor of change reason planning field is opened or not
		await this.openPlanningFieldAndFillValue(assert, 'change_reason');

		// Click on change impact planning field and assert wether editor of changed reason planning field is closed or not
		await this.openPlanningFieldAndFillValue(assert, 'change_impact');

		assert.dom('[data-test-id="change_reason"] .froala-editor-container .fr-element')
			.doesNotExist('change_reason planning field is closed after clicking on another planning field as it has no value set');
	});

	// 4.
	test('Should not close the planning field editor on click of another planning field if value is set', async function(assert) {
		await this.renderComponent();
		assert.expect(4);

		// Click on change reason planning field, assert wether editor of change reason planning field is opened or not and set value
		await this.openPlanningFieldAndFillValue(assert, 'change_reason', 'change reason');

		// Click on change impact planning field and assert wether editor of changed reason planning field is still open or not
		await this.openPlanningFieldAndFillValue(assert, 'change_impact');

		assert.dom('[data-test-id="change_reason"] .froala-editor-container .fr-element')
			.exists('change_reason planning field is in open state even after clicking on another planning field as it has value set');
	});

	// 5.
	test('Should be able to disable/enable, hide/show planning fields via market place app', async function(assert) {
		const marketplaceAdapter = this.owner.lookup('service:marketplaceAdapter');

		await this.renderComponent();

		// Disable via mkp
		marketplaceAdapter.triggerAction('newChange', 'disable', {field: 'planningFields'});
		await settled();
		assert.dom('.planning-fields-container .planning-field .empty-container button:disabled').exists({count: 4+2}, '4 default planning fields & 2 custom planning field are disabled, via mkp disable trigger');

		// Enable via mkp
		marketplaceAdapter.triggerAction('newChange', 'enable', {field: 'planningFields'});
		await settled();
		assert.dom('.planning-fields-container .planning-field .empty-container button:not([disabled])').exists({count: 4+2}, '4 default planning fields & 2 custom planning field are enabled back, via mkp enable trigger');

		// Hide via mkp
		marketplaceAdapter.triggerAction('newChange', 'hide', {field: 'planningFields'});
		await settled();
		assert.dom('.planning-fields-container').doesNotExist('All the planning fields are hidden, via mkp hide trigger');

		// Show via mkp
		marketplaceAdapter.triggerAction('newChange', 'show', {field: 'planningFields'});
		await settled();
		assert.dom('.planning-fields-container .planning-field .empty-container button').exists({count: 4+2}, 'All 6 planning fields are shown, via mkp show trigger');

		this.owner.destroy('service:marketplaceAdapter');
	});
});
