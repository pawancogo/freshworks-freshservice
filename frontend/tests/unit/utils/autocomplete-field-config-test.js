import { setupTest } from 'ember-qunit';
import { module, test } from 'qunit';
import { buildFBAutocompleteSchema } from 'freshservice/utils/form-field-utils/autocomplete-field-config';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import {
	AUTOCOMPLETE_RENDER_COMPONENT_PATH
} from 'freshservice/constants/common/autocomplete-field-constants';
import { deepCloneNestedObject } from 'freshservice/utils/common';

const fieldMapMock = {
	'auto-complete': (field) => deepCloneNestedObject({
		name: 'workspace_id',
		label: field.label,
		inputType: 'auto-complete',
		placeholder: 'select workspace',
		renderInPlace: true,
		required: true,
	}),
};

const workspaceFieldMock = () =>  deepCloneNestedObject({
	name: 'workspace_id',
	label: 'Workspace',
	description: 'Default Workspace',
	fieldType: 'default_workspace',
	position: 0,
	defaultField: true,
	required: false,
	nestedFields: [],
	sections: [],
	lookupConfig: null,
	switchToAutocomplete: true,
	isWorkspaceField: true
});

const requesterFieldMock = () =>  deepCloneNestedObject({
	name: 'requester_id',
	label: 'Workspace',
	description: 'Requester',
	fieldType: 'requester',
	position: 0,
	defaultField: true,
	required: false,
	nestedFields: [],
	sections: [],
	lookupConfig: null
});

const configMock = () => deepCloneNestedObject({
	placeholder: 'fs.common.placeholders.workspace'
});

module('Unit | Utility | Autocomplete-Field-Config', function (hooks) {
	setupTest(hooks);
	setupTranslations(hooks);

	test('MSP_ENV: buildFBAutocompleteSchema - TPCR Generate the field config for autocomplete render component', function (assert) {
		const finalField = buildFBAutocompleteSchema({ fieldMap: fieldMapMock, field: workspaceFieldMock(), config: configMock(), intl: this.intl });
		assert.equal(finalField.inputType, 'render-component');
		assert.equal(finalField.fieldOptions.componentPath, AUTOCOMPLETE_RENDER_COMPONENT_PATH);
		assert.equal(finalField.fieldOptions.optionsComponent, 'ui-components/dropdown/workspace/select-option');
		assert.equal(finalField.fieldOptions.selectedItemComponent, 'ui-components/dropdown/workspace/selected-option');
	});

	test('MSP_ENV: buildFBAutocompleteSchema - without fieldMap', function (assert) {
		const finalField = buildFBAutocompleteSchema({ fieldMap: null, field: workspaceFieldMock(), config: configMock(), intl: this.intl });
		assert.equal(finalField.inputType, 'render-component');
		assert.equal(finalField.fieldOptions.componentPath, AUTOCOMPLETE_RENDER_COMPONENT_PATH);
		assert.equal(finalField.fieldOptions.optionsComponent, 'ui-components/dropdown/workspace/select-option');
		assert.equal(finalField.fieldOptions.selectedItemComponent, 'ui-components/dropdown/workspace/selected-option');
	});

	test('MSP_ENV: buildFBAutocompleteSchema - generate api with privilege in queryparam', function (assert) {
		const field = workspaceFieldMock();
		field.additionalParams = {
			privilege: 'manage-tickets'
		};
		const finalField = buildFBAutocompleteSchema({ fieldMap: null, field, config: configMock(), intl: this.intl });
		assert.equal(finalField.inputType, 'render-component');
		assert.equal(finalField.link, '/search/autocomplete/workspaces?privilege=manage-tickets');
	});

	test('MSP_ENV: buildFBAutocompleteSchema - use the component paths if defined in fieldOptions', function (assert) {
		const field = requesterFieldMock();
		field.fieldOptions = {
			optionsComponent: '/options-path',
			selectedItemComponent: '/selected-item-path'
		}
		const finalField = buildFBAutocompleteSchema({ fieldMap: null, field, config: configMock(), intl: this.intl });
		assert.equal(finalField.inputType, 'render-component');
		assert.equal(finalField.fieldOptions.componentPath, AUTOCOMPLETE_RENDER_COMPONENT_PATH);
		assert.equal(finalField.fieldOptions.optionsComponent, '/options-path');
		assert.equal(finalField.fieldOptions.selectedItemComponent, '/selected-item-path');
	});
});
