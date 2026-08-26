import { module, test } from "qunit";
import { setupRenderingTest } from "ember-qunit";
import { render, fillIn } from "@ember/test-helpers";
import { hbs } from "ember-cli-htmlbars";
import sinon from "sinon";
import { setupMirage } from "ember-cli-mirage/test-support";
import { selectChoose } from 'ember-power-select/test-support/helpers';

import { setupTranslations } from "freshservice/tests/lib/intl";
import userListFilter from "freshservice/tests/pages/components/module-sam/user-list-filter";
import { setupSinonSandbox } from "freshservice/tests/lib/sinon-context";
import {stubCurrentAccount} from "freshservice/tests/lib/stub-current-account";



async function renderComponent() {

	await render(hbs`<UiComponents::UiListFilter::FilterHeader/>
		<Module-Sam::Details::Users::ListFilter
			@meta			= {{this.meta}}
			@filter			= {{this.filter}}
			@refreshFilter	= {{this.refreshFilter}}
		/>`);
}

module("Integration | Component | module-sam | details | users | list-filter", function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	test("it should apply the selected filter", async function (assert) {
		// Arrange
		let refreshFilterSpy = sinon.spy();
		const filterParam = '[{"condition":"source","operator":"is_in","value":"0","data":[{"name":"0","value":"microsoft","selectType":"multi-select"}]}]';
		this.setProperties({
			meta: { sources: ['microsoft'] },
			filter: null,
			refreshFilter: refreshFilterSpy
		});

		// Act - select filter fields via ui
		await renderComponent();
		await selectChoose(userListFilter.sourceDropdown, 'microsoft');
		await userListFilter.clickFilterApply();
		assert.ok(
			refreshFilterSpy.calledWithExactly(filterParam),
			"'applyFilter()' was called with expected filter params on 'Apply' click"
		);
	});

	test("it should triggers apply custom suggestion", async function(assert) {
		stubCurrentAccount({
			features: ['saas_app_management', 'saas_app_management_trial'],
		});
		this.setProperties({
			meta:  { sources: {'1': 'Box'}, usageColumns: {'role':{'data_type':'df_string_02','choices':['Admin','Co-Admin','User']},'space_allocated':{'data_type':'df_number_01'}}, states: ['Active', 'Inactive'] },
		});
		// Act
		await renderComponent();
		await fillIn(userListFilter.boxAdditionalColumnRoleDropdown + ' input', 'dev');
		await userListFilter.clickBoxAdditionalColumnRoleDropdownOptions();
		assert.ok(userListFilter.boxAdditionalColumnRoleDropdownValue,'dev');
	});

	test("it should reset params when 'Reset' button is clicked", async function (assert) {
		let refreshFilterSpy = sinon.spy();
		this.setProperties({
			meta:  { sources: ['microsoft'] },
			filter: null,
			refreshFilter: refreshFilterSpy
		});
		// Act
		await renderComponent();
		await userListFilter.clickResetFilter();
		// Assert
		assert.ok(refreshFilterSpy.calledOnceWithExactly('all', true), "resetFilter() was called as expected");
		assert.equal(this.get('filterParam'), null, "On reset filter data should be resetted to null");
	});

	test("it should not display license type dropdown if not present in usage columns", async function(assert) {
		stubCurrentAccount({
			features: ['saas_app_management', 'saas_app_management_trial'],
		});
		this.setProperties({
			meta:  { sources: {'1': 'Box'}, usageColumns: {'role':{'data_type':'df_string_02','choices':['Admin','Co-Admin','User']},'space_allocated':{'data_type':'df_number_01'}} }
		});
		// Act
		await renderComponent();
		assert.notOk(userListFilter.isLicenseTypeDropdownVisible, 'License type dropdown should not be visible');
	});

	test("it should display license type dropdown if present in usage columns", async function(assert) {
		stubCurrentAccount({
			features: ['saas_app_management', 'saas_app_management_trial'],
		});
		this.setProperties({
			meta:  { sources: {'1': 'Microsoft 365'}, usageColumns: {'license_type':{'data_type':'df_string_array_01','choices':[]}} }
		});
		// Act
		await renderComponent();
		assert.ok(userListFilter.isLicenseTypeDropdownVisible, 'License type dropdown should be visible');
	});

	test("it should set filter based on filterParam arg", async function(assert) {
		const filterParam = [
			{'condition':'license_type','operator':'is_in','value':'a', 'data':[{'value':'a','name':'a'}]}
		];
		stubCurrentAccount({
			features: ['saas_app_management', 'saas_app_management_trial'],
		});
		this.setProperties({
			meta:  { sources: {'1': 'Microsoft 365'}, usageColumns: {'license_type':{'data_type':'df_string_array_01','choices':['a', 'b']}} },
			filter: filterParam
		});
		// Act
		await renderComponent();
		assert.equal(userListFilter.licenseTypeValues.length, 1, 'Filter arg and choices should match');
	});

	test("should trigger API call when department is searched", async function(assert) {
		var mockRequest = sinon.fake(() => ({results:[{id:1, value: 'Development'}]}));
		const queryParams = {q: 'develop', qf: 'name'};
		this.server.get('/api/_/departments/search', mockRequest, 200);
		this.setProperties({
			filter: [],
			meta: {}
		});
		// Act
		await renderComponent();
		await fillIn(userListFilter.departmentDropdown + ' input', 'develop');
		assert.ok(mockRequest.calledOnce, "On search department API call is triggered");
		assert.deepEqual(mockRequest.lastArg.queryParams, queryParams, "Request query params should match");
	});

		test("it should display state filter dropdown only if it is SaaS app", async function(assert) {
				stubCurrentAccount({
						features: ['saas_app_management', 'saas_app_management_trial'],
				});
				this.setProperties({
						meta:  { isApplicationSaasType: true, sources: {'1': 'Microsoft 365'}, usageColumns: {'license_type':{'data_type':'df_string_array_01','choices':[]}} }
				});
				await renderComponent();
				assert.ok(userListFilter.isStateFilterVisible, 'State filter dropdown should be visible');
		});

		test("it should not display state filter dropdown if it is not SaaS app", async function(assert) {
				stubCurrentAccount({
						features: ['saas_app_management', 'saas_app_management_trial'],
				});
				this.setProperties({
						meta:  { isApplicationSaasType: false, sources: {'1': 'Microsoft 365'}, usageColumns: {'license_type':{'data_type':'df_string_array_01','choices':[]}} }
				});
				await renderComponent();
				assert.notOk(userListFilter.isStateFilterVisible, 'State filter dropdown should not be visible');
		});

});
