import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { click, render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";

module('Integration | Component | module-workloads/header/entity-type-filter', function (hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(function () {
		stubCurrentAccount({
			features: ['fr_project', 'itil_modules']
		});
		stubCurrentUser({
			privileges: ['view_changes', 'view_problems', 'view_releases', 'manage_tickets', 'view_projects']
		});
		this.set('onEntityTypeFilter', () => { });
		this.entity_filters = 'problem,change,ticket,release,task,project_task';
	})

	hooks.afterEach(function () {
		this.owner.destroy("service:current-user");
		this.owner.destroy("service:current-account");
	});
	test('it should render the entity filter dropdown', async function (assert) {
		await render(hbs`<ModuleWorkloads::Header::EntityTypeFilter @entity_filters={{this.entity_filters}} @doFilter={{this.onEntityTypeFilter}} @setFilterState={{this.onEntityTypeFilter}}/>`);
		let entityBtn = this.element.querySelector('.ember-basic-dropdown-trigger');
		await click(entityBtn);
		let ticketCheckBox = this.element.querySelector('#wlm-entity-type-choices-ticket');
		await click(ticketCheckBox);
		let allCheckBox = this.element.querySelector('#wlm-entity-type-all');
		await click(allCheckBox);
		let selectAllCheckBox = this.element.querySelector('#wlm-entity-type-all');
		await click(selectAllCheckBox);
		let ticketAllCheckBox = this.element.querySelector('#wlm-entity-type-choices-ticket');
		await click(ticketAllCheckBox);
		let uncheckedBox = this.element.querySelector('#wlm-entity-type-choices-ticket');
		await click(uncheckedBox);
		let allUnselectCheckBox = this.element.querySelector('#wlm-entity-type-all');
		await click(allUnselectCheckBox);
		await render(hbs`<ModuleWorkloads::Header::EntityTypeFilter @setFilterState={{this.onEntityTypeFilter}} @entity_filters="problem" @doFilter={{this.onEntityTypeFilter}} />`);
		assert.dom('[data-test-id="wlm-capacity-header-entity-filter-dd-trigger"]').exists();
	});

	test('it should not shown project task on assume identity', async function (assert) {
		stubCurrentUser({
			privileges: ['view_changes', 'view_problems', 'view_releases', 'manage_tickets', 'view_projects'],
			isAssumedUser: true
		});
		await render(hbs`<ModuleWorkloads::Header::EntityTypeFilter @entity_filters={{this.entity_filters}} @setFilterState={{this.onEntityTypeFilter}} @doFilter={{this.onEntityTypeFilter}} />`);
		let entityBtn = this.element.querySelector('.ember-basic-dropdown-trigger');
		await click(entityBtn);
		let projectTaskCheckbox = this.element.querySelector('#wlm-entity-type-choices-project_task');
		assert.dom(projectTaskCheckbox).doesNotExist();
	});

});
