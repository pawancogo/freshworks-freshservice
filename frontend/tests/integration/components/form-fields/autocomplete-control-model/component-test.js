// render this component using dynamic-form-for with json
// render this component as a individual field within form-for/dynamic-form-for
// render this component as a standalone control

import { setProperties } from '@ember/object';
import { render, settled } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import AutoCompletePage from 'freshservice/tests/pages/components/form-fields/autocomplete-control-model-page';
import { deepCloneNestedObject } from 'freshservice/utils/common';
import { module, test } from 'qunit';
import sinon from 'sinon';

const renderComponentTypeFieldConfig = (multiple = false) =>
	deepCloneNestedObject({
		name: 'workspace_id',
		label: 'Workspace',
		allowNull: false,
		position: null,
		inputType: 'render-component',
		defaultField: true,
		editable: true,
		link: '/search/autocomplete/workspaces?privilege=manage_tickets',
		placeholder: 'Select workspace',
		optionTargetPath: 'results',
		optionLabelPath: 'name',
		renderInPlace: true,
		disableCamelize: false,
		required: true,
		fieldOptions: {
			allowClear: false,
			optionsComponent: 'ui-components/dropdown/workspace/select-option',
			selectedItemComponent: 'ui-components/dropdown/workspace/selected-option',
			componentPath: 'form-fields/autocomplete-control-model',
			multiple: multiple
		},
	});

const getProperties = (multiple) =>
	deepCloneNestedObject({
		propertyName: 'workspaceId',
		formSchema: {
			fields: [renderComponentTypeFieldConfig(multiple)],
		},
		modelSchema: {
			workspaceId: null,
		},
	});

async function renderDynamicForm() {
	await render(hbs`
		<DynamicFormFor
			@schema	= {{this.formSchema}}
			@model	= {{this.modelSchema}} as |f|>
			<f.drawForm/>
		</DynamicFormFor>
	`);
}

async function renderDynamicFormWithAction() {
	await render(hbs`
		<DynamicFormFor
			@schema	= {{this.formSchema}}
			@model	= {{this.modelSchema}}
			@update	= {{this.updateAction}}
			@onFieldChange = {{this.onFieldChange}}
			@fieldActions = {{this.fieldActions}} as |f|>
			<f.drawForm/>
		</DynamicFormFor>
	`);
}

async function renderFieldInForm() {
	await render(hbs`
		<FormFor
			@object	= {{this.modelSchema}} as |f|>
			{{f.render-component this.propertyName
				form=f
				model=this.modelSchema
				schema=this.fieldSchema
				fieldOptions=this.fieldSchema.fieldOptions
			}}
		</FormFor>
	`);
}

module(
	'Integration | Component | form-fields/autocomplete-control-model',
	function (hooks) {
		setupRenderingTest(hooks);
		setupTranslations(hooks);
		setupMirage(hooks);

		test('MSP_ENV: render autocomplete control within dynamic-form-for', async function (assert) {
			setProperties(this, getProperties());
			await renderDynamicForm();
			await settled();
			assert.ok(AutoCompletePage.control.fieldVisible);
		});

		test('MSP_ENV: autocomplete control search and select first element', async function (assert) {
			setProperties(this, getProperties());
			await renderDynamicForm();
			assert.ok(AutoCompletePage.control.fieldVisible);
			await AutoCompletePage.control.clickRenderComponent();
			await AutoCompletePage.control.fillText('HR Admin');
			assert.ok(
				AutoCompletePage.control.dropdown.options.length > 0,
				'Dropdown has options'
			);
			await AutoCompletePage.control.selectFirstDropdownOption();
			assert.equal(AutoCompletePage.control.selectedItemText, 'HR Admin');
		});

		test('MSP_ENV: autocomplete control - onUpdate callback validation', async function (assert) {
			setProperties(this, getProperties());
			const updateActionSpy = sinon.spy();
			this.set('updateAction', updateActionSpy);
			await renderDynamicFormWithAction();
			assert.ok(AutoCompletePage.control.fieldVisible);
			await AutoCompletePage.control.clickRenderComponent();
			await AutoCompletePage.control.fillText('HR Admin');
			await AutoCompletePage.control.selectFirstDropdownOption();
			assert.ok(updateActionSpy.calledOnce, 'update callback called on select');
		});

		test('MSP_ENV: autocomplete control - multiple selection scenario', async function (assert) {
			const componentProperties = getProperties(true);
			setProperties(this, componentProperties);
			await renderDynamicForm();
			assert.ok(AutoCompletePage.control.fieldVisible);
			await AutoCompletePage.control.clickRenderComponent();
			await AutoCompletePage.control.fillText('HR Admin');
			await AutoCompletePage.control.selectFirstDropdownOption();
			await AutoCompletePage.control.clickRenderComponent();
			await AutoCompletePage.control.fillText('Finance');
			await AutoCompletePage.control.selectSecondDropdownOption();
			assert.ok(AutoCompletePage.control.selectedItems.length, 2);
		});

		test('MSP_ENV: autocomplete control - onFieldChange callback validation', async function (assert) {
			const componentProperties = getProperties(true);
			const updateActionSpy = sinon.spy();
			this.set('updateAction', updateActionSpy);
			const onFieldChangeSpy = sinon.spy();
			this.set('onFieldChange', onFieldChangeSpy);
			setProperties(this, componentProperties);
			await renderDynamicFormWithAction();
			assert.ok(AutoCompletePage.control.fieldVisible);
			await AutoCompletePage.control.clickRenderComponent();
			await AutoCompletePage.control.fillText('HR Admin');
			await AutoCompletePage.control.selectFirstDropdownOption();
			assert.ok(onFieldChangeSpy.calledOnce, 'update callback called on select');
		});

		test('MSP_ENV: render autocomplete control as form field within form', async function (assert) {
			const fieldSchema = renderComponentTypeFieldConfig();
			fieldSchema.required = false;
			setProperties(this, {
				fieldSchema,
				modelShema: {},
				propertyName: 'workspaceId'
			});
			await renderFieldInForm();
			assert.ok(AutoCompletePage.control.fieldVisible);
		});



		test('MSP_ENV: render autocomplete control as field without parent form', async function (assert) {
			const fieldSchema = renderComponentTypeFieldConfig();
			fieldSchema.required = false;
			setProperties(this, {
				field: fieldSchema,
				modelShema: {},
				formScope: {}
			});
			await render(hbs`
				<FormFields::RenderComponent
					@object					= {{this.modelSchema}}
					@propertyName		= "workspaceId"
					@schema					= {{this.field}}
					@formScope			= {{this.formScope}}
					@fieldOptions		= {{this.field.fieldOptions}}
				/>
			`);
			assert.ok(AutoCompletePage.control.fieldVisible);
			await AutoCompletePage.control.clickRenderComponent();
			await AutoCompletePage.control.fillText('HR Admin');
			await AutoCompletePage.control.selectFirstDropdownOption();
			assert.equal(AutoCompletePage.control.selectedItemText, 'HR Admin');
		});

		test('MSP_ENV: autocomplete control - apply override search callback only if passed for the property', async function (assert) {
			setProperties(this, getProperties());
			const updateActionSpy = sinon.spy();
			this.set('updateAction', updateActionSpy);
			const fieldActions = {
				'workspaceId': {
					overrideSearchResults: (_, workspaces) => {
						return workspaces.filter(workspace => workspace.template_type === 'blank_template')
					}
				}
			};
			this.set('fieldActions', fieldActions);
			await renderDynamicFormWithAction();
			assert.ok(AutoCompletePage.control.fieldVisible);
			await AutoCompletePage.control.clickRenderComponent();
			await AutoCompletePage.control.fillText('Test');
			assert.equal(AutoCompletePage.control.dropdown.options.length,3);
			assert.equal(AutoCompletePage.control.dropdown.options.objectAt(0).name, 'Test workspace');
			assert.equal(AutoCompletePage.control.dropdown.options.objectAt(1).name, 'Sample IT workspace');
		});

		test('MSP_ENV: autocomplete control - do not apply override search callback only if property doesnt match', async function (assert) {
			setProperties(this, getProperties());
			const updateActionSpy = sinon.spy();
			this.set('updateAction', updateActionSpy);
			const fieldActions = {
				'tags': {
					overrideSearchResults: (propertyName, tags) => {
						return tags
					}
				}
			};
			this.set('fieldActions', fieldActions);
			await renderDynamicFormWithAction();
			assert.ok(AutoCompletePage.control.fieldVisible);
			await AutoCompletePage.control.clickRenderComponent();
			await AutoCompletePage.control.fillText('Test');
			assert.ok(AutoCompletePage.control.dropdown.options.length > 0, 'Dropdown has options');
		});
	}
);
