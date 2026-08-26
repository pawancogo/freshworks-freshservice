import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, click } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupTranslations } from 'freshservice/tests/lib/intl';

module('Integration | Component | module-workloads/manage-assignment-slider/list/sort', function(hooks) {
  setupRenderingTest(hooks);
  setupTranslations(hooks);

  hooks.beforeEach(function () {
	let sortOptions = ['created_at', 'updated_at', 'planned_start_date', 'planned_end_date'];
	this.set('sortOptions', sortOptions);
	this.set('currentEntityType',['ticket'])
  });


  test('it should renders the component', async function(assert) {
    await render(hbs`<ModuleWorkloads::ManageAssignmentSlider::List::Sort
			@sortBy = {{'created_at'}}
			@sortOptions = {{this.sortOptions}}
			@currentEntityType = {{this.currentEntityType}}
			@sortOrder = 'desc'/>`);
		assert.dom('[data-test-id="wlm-mas-sort-trigger"]').exists();
  });

	test('it should display all the sort by options in dropdown', async function(assert) {
		await render(hbs`<ModuleWorkloads::ManageAssignmentSlider::List::Sort
			@sortBy = {{'created_at'}}
			@sortOptions = {{this.sortOptions}}
			@currentEntityType = {{this.currentEntityType}}
			@sortOrder = 'desc'/>`);
		await click('[data-test-id="wlm-mas-sort-trigger"]');
		assert.dom('[data-test-id="wlm-mas-sort-by-option-created_at"]').exists();
		assert.dom('[data-test-id="wlm-mas-sort-by-option-updated_at"]').exists();
		assert.dom('[data-test-id="wlm-mas-sort-by-option-planned_start_date"]').exists();
		assert.dom('[data-test-id="wlm-mas-sort-by-option-planned_end_date"]').exists();
  });

	test('it should asc and desc sort order options in dropdown', async function(assert) {
    await render(hbs`<ModuleWorkloads::ManageAssignmentSlider::List::Sort
			@sortBy = {{'created_at'}}
			@sortOptions = {{this.sortOptions}}
			@currentEntityType = {{this.currentEntityType}}
			@sortOrder = 'desc'/>`);
		await click('[data-test-id="wlm-mas-sort-trigger"]');
		assert.dom('[data-test-id="wlm-mas-sort-order-option-asc"]').exists();
		assert.dom('[data-test-id="wlm-mas-sort-order-option-desc"]').exists();
  });

	test('it should call the doSort method with ascending sortOrder', async function(assert) {
		this.set('doSort', function(sortBy, sortOrder) {
			assert.equal(sortBy, 'created_at');
			assert.equal(sortOrder, 'asc')
		})
    await render(hbs`<ModuleWorkloads::ManageAssignmentSlider::List::Sort
			@sortBy = {{'created_at'}}
			@sortOptions = {{this.sortOptions}}
			@currentEntityType = {{this.currentEntityType}}
			@sortOrder = 'desc'
			@doSort = {{this.doSort}}/>`);
		await click('[data-test-id="wlm-mas-sort-trigger"]');
		await click('[data-test-id="wlm-mas-sort-order-option-asc"]')
  });

	test('it should call the doSort method with descending sortOrder', async function(assert) {
		this.set('doSort', function(sortBy, sortOrder) {
			assert.equal(sortBy, 'created_at');
			assert.equal(sortOrder, 'desc')
		})
    await render(hbs`<ModuleWorkloads::ManageAssignmentSlider::List::Sort
			@sortBy = {{'created_at'}}
			@sortOptions = {{this.sortOptions}}
			@currentEntityType = {{this.currentEntityType}}
			@sortOrder = 'asc'
			@doSort = {{this.doSort}}/>`);
		await click('[data-test-id="wlm-mas-sort-trigger"]');
		await click('[data-test-id="wlm-mas-sort-order-option-desc"]')
  });

	test('it should call the doSort method with sort-by planned start date', async function(assert) {
		this.set('doSort', function(sortBy, sortOrder) {
			assert.equal(sortBy, 'planned_start_date');
			assert.equal(sortOrder, 'asc')
		})
    await render(hbs`<ModuleWorkloads::ManageAssignmentSlider::List::Sort
			@sortBy = {{'created_at'}}
			@sortOptions = {{this.sortOptions}}
			@currentEntityType = {{this.currentEntityType}}
			@sortOrder = 'asc'
			@doSort = {{this.doSort}}/>`);
		await click('[data-test-id="wlm-mas-sort-trigger"]');
		await click('[data-test-id="wlm-mas-sort-by-option-planned_start_date"]')
  });

	test('it should call the doSort method with sort-by planned end date', async function(assert) {
		this.set('doSort', function(sortBy, sortOrder) {
			assert.equal(sortBy, 'planned_end_date');
			assert.equal(sortOrder, 'asc')
		})
    await render(hbs`<ModuleWorkloads::ManageAssignmentSlider::List::Sort
			@sortBy = {{'created_at'}}
			@sortOptions = {{this.sortOptions}}
			@currentEntityType = {{this.currentEntityType}}
			@sortOrder = 'asc'
			@doSort = {{this.doSort}}/>`);
		await click('[data-test-id="wlm-mas-sort-trigger"]');
		await click('[data-test-id="wlm-mas-sort-by-option-planned_end_date"]')
  });

	test('it should call the doSort method with sort-by update at', async function(assert) {
		this.set('doSort', function(sortBy, sortOrder) {
			assert.equal(sortBy, 'updated_at');
			assert.equal(sortOrder, 'asc')
		})
    await render(hbs`<ModuleWorkloads::ManageAssignmentSlider::List::Sort
			@sortBy = {{'created_at'}}
			@sortOptions = {{this.sortOptions}}
			@currentEntityType = {{this.currentEntityType}}
			@sortOrder = 'asc'
			@doSort = {{this.doSort}}/>`);
		await click('[data-test-id="wlm-mas-sort-trigger"]');
		await click('[data-test-id="wlm-mas-sort-by-option-updated_at"]')
  });
});
