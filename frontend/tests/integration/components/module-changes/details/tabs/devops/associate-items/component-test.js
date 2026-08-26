import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, settled } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { selectChoose } from 'ember-power-select/test-support';
import associateItems from 'freshservice/tests/pages/components/module-changes/details/tabs/associate-items';
import advanceFilter from 'freshservice/tests/pages/components/ui-components/advanced-filter/advance-filter';


module('Integration | Component | module-changes/details/tabs/devops/associate-items', function(hooks) {
  setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(function(assert) {
		/* eslint-disable */
		let router = this.owner.lookup("router:main");
		router.currentRoute = {
			queryParams: {
				changeId: '1',
				iframe: 'true'
			}
		}
		this.setProperties({
			entityType: 'work-item',
			showToasterMsg: function() {
				assert.ok('Toaster msg cb invoked');
			},
			showModal: true,
			closeModal: function() {},
			errorToasterMsg: (msg, type) => {
				let intl = this.owner.lookup("service:intl");
				assert.equal(msg, intl.t('fs.errors.something_went_wrong'));
				assert.equal(type, 'error');
			}
		});
		this.server.createList('connection', 2);
		this.server.createList('work-item', 100);
	})

	hooks.after(function() {
		localStorage.removeItem("devops-association-options");
	})

  test('Should prefill the 1st connection and org name of that connection on select of app', async function(assert) {
    await render(hbs`
			<ModuleChanges::Details::Tabs::Devops::AssociateItems
				@entityType={{this.entityType}}
				@showToasterMsg={{this.showToasterMsg}}
				@showModal={{this.showModal}}
				@closeModal={{this.closeModal}}
			/>
    `);

		await selectChoose(associateItems.appSelector, 'Azure DevOps');
		assert.equal(associateItems.orgName,  this.server.db.connections[0].app_meta.org_name);
  });

	test('Should show list of items for association on click of filter btn and select all items and assoicate', async function(assert) {
		assert.expect(2); // checking successful toaster msg is shown
		let intl = this.owner.lookup("service:intl");
		this.setProperties({
			showToasterMsg: function(msg, type) {
				assert.equal(msg, intl.t('fs.devops.association.update_msg', {
					count: 100
				}));
				assert.equal(type, 'success');
			}
		})

			await render(hbs`
			<ModuleChanges::Details::Tabs::Devops::AssociateItems
				@entityType={{this.entityType}}
				@showToasterMsg={{this.showToasterMsg}}
				@showModal={{this.showModal}}
				@closeModal={{this.closeModal}}
			/>
		`);

		await selectChoose(associateItems.appSelector, 'Azure DevOps');
		await selectChoose(associateItems.connectionSelector, this.server.db.connections[1].connection_name);

		await associateItems.triggerProjectDropdown();
		await associateItems.fillProject('test');
		await associateItems.clickProjectAddOption();

		await advanceFilter.clickAddCondtion();
		await associateItems.fillKeyFieldInput('created')
		await advanceFilter.clickFirstFieldOption();
		await advanceFilter.clickFirstOption();

		await advanceFilter.clickAddCondtion();
		await advanceFilter.clickFirstFieldOption();
		await advanceFilter.clickFirstOption();
		await advanceFilter.fillInputField('new title')

		await associateItems.clickFilterBtn();
		await associateItems.clickLoadMoreBtn();
		await associateItems.clickSelectAll();
		await associateItems.clickAddBtn();
	});

	test('Should fetch list of items for association on query based filter search and select all items and assoicate', async function(assert) {
		assert.expect(2); // checking successful toaster msg is shown
		let intl = this.owner.lookup("service:intl");
		this.setProperties({
			showToasterMsg: function(msg, type) {
				assert.equal(msg, intl.t('fs.devops.association.update_msg', {
					count: 100
				}));
				assert.equal(type, 'success');
			}
		})

			await render(hbs`
			<ModuleChanges::Details::Tabs::Devops::AssociateItems
				@entityType={{this.entityType}}
				@showToasterMsg={{this.showToasterMsg}}
				@showModal={{this.showModal}}
				@closeModal={{this.closeModal}}
			/>
		`);

		await selectChoose(associateItems.appSelector, 'Azure DevOps');
		await selectChoose(associateItems.connectionSelector, this.server.db.connections[1].connection_name);

		await associateItems.triggerProjectDropdown();
		await associateItems.fillProject('test');
		await associateItems.clickProjectAddOption();

		await associateItems.selectConditionFilter();
		await associateItems.selectQuerySearch();
		await associateItems.fillQueryField('status = "Open" AND priority = "high" ORDER BY priority DESC');

		await associateItems.clickFilterBtn();
		await associateItems.clickLoadMoreBtn();
		await associateItems.clickSelectAll();
		await associateItems.clickAddBtn();
	});

	test('Should associate the PR items on click of add btn', async function(assert) {
		assert.expect(2);
		let intl = this.owner.lookup("service:intl");
		this.setProperties({
			entityType: 'pull-request',
			showToasterMsg: function(msg, type) {
				assert.equal(msg, intl.t('fs.devops.association.update_msg', {
					count: 90,
				}));
				assert.equal(type, 'success');
			}
		});

		this.server.post('/api/_/changes/:id/pull-requests/associate', {}, 200);

		await render(hbs`
		<ModuleChanges::Details::Tabs::Devops::AssociateItems
			@entityType={{this.entityType}}
			@showToasterMsg={{this.showToasterMsg}}
			@showModal={{this.showModal}}
			@closeModal={{this.closeModal}}
		/>
		`);

		await selectChoose(associateItems.appSelector, 'Azure DevOps');

		await associateItems.triggerProjectDropdown();
		await associateItems.fillProject('test');
		await associateItems.clickProjectAddOption();
		await associateItems.clickFilterBtn();

		await associateItems.clickSelectAll();
		await associateItems.clickAddBtn();
	});

	test('Should allow the user to enter org name when github is selected', async function(assert) {
		const orgName = 'test org';
		this.setProperties({
			entityType: 'pull-request'
		});

		await render(hbs`
		<ModuleChanges::Details::Tabs::Devops::AssociateItems
			@entityType={{this.entityType}}
			@showToasterMsg={{this.showToasterMsg}}
			@showModal={{this.showModal}}
			@closeModal={{this.closeModal}}
		/>
		`);

		await selectChoose(associateItems.appSelector, 'Github');
		await associateItems.fillOrgName(orgName);
		assert.equal(associateItems.orgName, orgName);
	});

	test('Should throw error when associating items if there is 500 items are already associated', async function(assert) {
		assert.expect(2);
		let intl = this.owner.lookup("service:intl");
		this.setProperties({
			entityType: 'pull-request',
			showToasterMsg: function(msg, type) {
				assert.equal(msg, intl.t('fs.devops.association.association_max_limit', {
					count: 500,
					entity: intl.t('fs.devops.pull_requests')
				}));
				assert.equal(type, 'error');
			}
		});

		this.server.createList('work-item', 501);

		this.server.get('/api/_/changes/:id/pull-requests/associated-urls', (schema) => {
			const urls = schema.db.workItems.slice(1, 501).map(item => item.entityWebUrl);
			return { associated_entity_urls: urls };
		})

		await render(hbs`
		<ModuleChanges::Details::Tabs::Devops::AssociateItems
			@entityType={{this.entityType}}
			@showToasterMsg={{this.showToasterMsg}}
			@showModal={{this.showModal}}
			@closeModal={{this.closeModal}}
		/>
	`);
		await settled();

		await selectChoose(associateItems.appSelector, 'Azure DevOps');
		await associateItems.triggerProjectDropdown();
		await associateItems.fillProject('test');
		await associateItems.clickProjectAddOption();
		await associateItems.clickFilterBtn();
		await associateItems.clickSelectAll();
		await associateItems.clickAddBtn();
	})

	test('Should throw something went wrong when application api fails', async function(assert) {
		assert.expect(2);
		this.server.get('/api/_/devops-platform/applications/installed', {}, 500);

			await render(hbs`
			<ModuleChanges::Details::Tabs::Devops::AssociateItems
				@entityType={{this.entityType}}
				@showToasterMsg={{this.errorToasterMsg}}
				@showModal={{this.showModal}}
				@closeModal={{this.closeModal}}
			/>
		`);
	});

	test('Should throw something went wrong when connection api fails', async function(assert) {
		assert.expect(2);
		this.server.get('/api/_/devops-platform/connections', {}, 500);

			await render(hbs`
			<ModuleChanges::Details::Tabs::Devops::AssociateItems
				@entityType={{this.entityType}}
				@showToasterMsg={{this.errorToasterMsg}}
				@showModal={{this.showModal}}
				@closeModal={{this.closeModal}}
			/>
		`);
		await selectChoose(associateItems.appSelector, 'Azure DevOps');
	});

	test('Should throw something went wrong when list api fails', async function(assert) {
		assert.expect(2);
		this.server.post('/api/_/devops-platform/filter-index', {}, 500);

		//Adding the option value in local storage to cover when to show add option in Mandatory fields components
		localStorage.setItem('devops-association-options', JSON.stringify({2: {[this.server.db.connections[0].app_meta.org_name] : { project : ['test 1']}}}));

			await render(hbs`
			<ModuleChanges::Details::Tabs::Devops::AssociateItems
				@entityType={{this.entityType}}
				@showToasterMsg={{this.errorToasterMsg}}
				@showModal={{this.showModal}}
				@closeModal={{this.closeModal}}
			/>
		`);
		await selectChoose(associateItems.appSelector, 'Jira');
		await associateItems.triggerProjectDropdown();
		await associateItems.fillProject('test 1');
		await associateItems.clickProjectAddOption();
		await advanceFilter.clickAddCondtion();
		await associateItems.fillKeyFieldInput('updated')
		await advanceFilter.clickFirstFieldOption();
		await advanceFilter.clickFirstOption();

		await associateItems.clickFilterBtn();
	});

	test('Should throw something went wrong when associate api fails', async function(assert) {
		assert.expect(2);
		this.server.post('/api/_/changes/:id/work-items/associate', {}, 500);

			await render(hbs`
			<ModuleChanges::Details::Tabs::Devops::AssociateItems
				@entityType={{this.entityType}}
				@showToasterMsg={{this.errorToasterMsg}}
				@showModal={{this.showModal}}
				@closeModal={{this.closeModal}}
			/>
		`);
		await selectChoose(associateItems.appSelector, 'Jira');
		await associateItems.triggerProjectDropdown();
		await associateItems.fillProject('test');
		await associateItems.clickProjectAddOption();
		await associateItems.clickFilterBtn();
		await associateItems.clickSelectAll();
		await associateItems.clickAddBtn();
	});

	test('Should show the error msg from filter data API when payload is invalid', async function(assert) {
		assert.expect(2);
		const errorMsg = "The value 'ssdsd' does not exist for the field 'type'";
		this.setProperties({
			entityType: 'pull-request',
			showToasterMsg: function(msg, type) {
				assert.equal(msg, errorMsg)
				assert.equal(type, 'error');
			}
		});

		this.server.post('/api/_/devops-platform/filter-index', { errors: [{ code: 'invalid_payload', message: errorMsg}] }, 400);

		await render(hbs`
		<ModuleChanges::Details::Tabs::Devops::AssociateItems
			@entityType={{this.entityType}}
			@showToasterMsg={{this.showToasterMsg}}
			@showModal={{this.showModal}}
			@closeModal={{this.closeModal}}
		/>
	`);

		await selectChoose(associateItems.appSelector, 'Azure DevOps');

		await associateItems.triggerProjectDropdown();
		await associateItems.fillProject('test');
		await associateItems.clickProjectAddOption();
		await associateItems.clickFilterBtn();
	});

	test('Should show the error msg from filter data API when org name / project is invalid', async function(assert) {
		assert.expect(2);
		const intl = this.owner.lookup("service:intl");
		this.setProperties({
			entityType: 'pull-request',
			showToasterMsg: function(msg, type) {
				assert.equal(msg, intl.t('fs.devops.association.invalid_org_error', { mandatory_fields: `${intl.t('fs.devops.organisation')} / ${intl.t('fs.integrations.time_entry_apps.project')}` }))
				assert.equal(type, 'error');
			}
		});

		this.server.post('/api/_/devops-platform/filter-index', { errors: [{ code: 'invalid_org_or_project'}] }, 400);

		await render(hbs`
		<ModuleChanges::Details::Tabs::Devops::AssociateItems
			@entityType={{this.entityType}}
			@showToasterMsg={{this.showToasterMsg}}
			@showModal={{this.showModal}}
			@closeModal={{this.closeModal}}
		/>
	`);

		await selectChoose(associateItems.appSelector, 'Azure DevOps');

		await associateItems.triggerProjectDropdown();
		await associateItems.fillProject('test');
		await associateItems.clickProjectAddOption();
		await associateItems.clickFilterBtn();
	});

	test('Should show the error msg from filter data API when PAT is invalid', async function(assert) {
		assert.expect(2);
		const intl = this.owner.lookup("service:intl");
		this.setProperties({
			entityType: 'pull-request',
			showToasterMsg: function(msg, type) {
				assert.equal(msg, intl.t('fs.devops.association.invalid_pat', { app_name: "Azure DevOps" }))
				assert.equal(type, 'error');
			}
		});

		this.server.post('/api/_/devops-platform/filter-index', { errors: [{ code: 'invalid_pat'}] }, 400);

		await render(hbs`
		<ModuleChanges::Details::Tabs::Devops::AssociateItems
			@entityType={{this.entityType}}
			@showToasterMsg={{this.showToasterMsg}}
			@showModal={{this.showModal}}
			@closeModal={{this.closeModal}}
		/>
	`);

		await selectChoose(associateItems.appSelector, 'Azure DevOps');

		await associateItems.triggerProjectDropdown();
		await associateItems.fillProject('test');
		await associateItems.clickProjectAddOption();
		await associateItems.clickFilterBtn();
	});
});
