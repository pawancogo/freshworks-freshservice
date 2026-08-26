import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, click } from '@ember/test-helpers';

import hbs from 'htmlbars-inline-precompile';
import sams from 'freshservice/mirage/fixtures/sams';

import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { set } from '@ember/object';
import { selectChoose } from 'ember-power-select/test-support';
import moduleSamData from 'freshservice/mirage/constants/module-sam';
import { DEFAULT_SAAS_FILTER } from 'freshservice/constants/sam/list-filter';

const SLACK = sams.find((app) => app.id === 101);
const CI_MANAGER = {
  privileges: ["manage_ci", "view_ci"]
}

module('Integration | Component | module-sam | list-filter', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);

  hooks.beforeEach(async function() {
    this.store = this.owner.lookup('service:store');
    this.sam = SLACK;
    this.meta = {
      dashboardCardAttrs: {source_list: [{name: 'gsuite', value: 'gsuite'}]}
    }
		this.server.loadFixtures('applicationFields');
    await this.store.findAll('application-field');
    await this.store.findAll('workspace');
  });

  test('it doesn`t have workspace option in list filter when the account is single workspace account', async function(assert) {
    stubCurrentAccount(moduleSamData.ESM_FLAG_SINGLE_WORKSPACE);
    stubCurrentUser(CI_MANAGER);

    await render(hbs`
      <div id="reset-filter"></div>
      <ModuleSam::ListFilter
        @meta  = {{this.meta}}
        @model = {{this.sam}} />`);

    assert.dom('[data-test-id="list-filter"]').exists();
    assert.dom('[data-test-field-name="workspace_id"]').doesNotExist();
  });

  test('it has all workspace option by default with esm account', async function(assert) {
    stubCurrentAccount(moduleSamData.ESM_FLAG_MULTI_WORKSPACE);
    stubCurrentUser(CI_MANAGER);

    await render(hbs`
      <div id="reset-filter"></div>
      <ModuleSam::ListFilter
        @meta  = {{this.meta}}
        @model = {{this.sam}} />`);

    assert.dom('[data-test-id="list-filter"]').exists();
    assert.dom('[data-test-field-name="workspace_id"]').exists();
  });

  test('if apply filter option working as expected', async function(assert) {
    assert.expect(3);

    stubCurrentAccount(moduleSamData.ESM_FLAG_MULTI_WORKSPACE);
    stubCurrentUser(CI_MANAGER);
    set(this, 'applyFilter', () => { assert.ok('applyFilter was called')});

    await render(hbs`
      <div id="reset-filter"></div>
      <ModuleSam::ListFilter
        @meta  = {{this.meta}}  
        @applyFilter={{this.applyFilter}}
        @model = {{this.sam}} />`);

    assert.dom('[data-test-id="list-filter"]').exists();
    assert.dom('[data-test-field-name="workspace_id"]').exists();

    await click('[data-test-field-name="workspace_id"] .ember-power-select-trigger');
    await selectChoose('[data-test-field-name="workspace_id"]', '.ember-power-select-option', '0');
    await click('[data-test-id="btn-filter-apply"]');
  });

  test('Default filter option is working as expected', async function(assert) {
    let statusFilter = {
      condition: 'status_id',
      operator: 'is_in',
      value: 'managed'
    };
    let workspaceFilter = {
      condition: 'workspace_id',
      operator: 'is_in',
      value: '8'
    };

    this.filter = JSON.stringify([ statusFilter , workspaceFilter ]);
    stubCurrentAccount(moduleSamData.ESM_FLAG_MULTI_WORKSPACE);
    stubCurrentUser(CI_MANAGER);
    set(this, 'applyFilter', () => {});

    await render(hbs`
      <div id="reset-filter"></div>
      <ModuleSam::ListFilter
        @meta  = {{this.meta}}
        @applyFilter={{this.applyFilter}}
        @filter={{this.filter}}
        @model = {{this.sam}} /> `);

    assert.dom('[data-test-id="list-filter"]').exists();
    assert.dom('[data-test-field-name="workspace_id"]').exists();
    assert.dom('[data-test-field-name="status_id"] ul .ember-power-select-multiple-option ').hasText(this.intl.t('fs.applications.list.status_map.managed'))
  });

	test('Default filter option for Saas addon account is working as expected', async function(assert) {
		this.filterData = DEFAULT_SAAS_FILTER;
		stubCurrentAccount({
			subscription: {
				subscription_plan: 'Forest',
			},
			features: ['saas_app_management',
				'saas_app_management_trial',
				'contract'],
			...moduleSamData.ESM_FLAG_MULTI_WORKSPACE,
			currencySymbol: '$',
		});
		stubCurrentUser(CI_MANAGER);
		set(this, 'applyFilter', () => {});

		await render(hbs`
      <div id="reset-filter"></div>
      <ModuleSam::ListFilter
        @meta  = {{this.meta}}
        @applyFilter={{this.applyFilter}}
        @filter={{this.filterData}}
        @model = {{this.sam}} /> `);

		assert.dom('[data-test-id="list-filter"]').exists();
		assert.dom('[data-test-field-name="workspace_id"]').exists();
		assert.dom('[data-test-field-name="status_id"] ul .ember-power-select-multiple-option ').hasText(this.intl.t('fs.applications.list.status_map.managed'))
		assert.dom('[data-test-field-name="application_type"] ul .ember-power-select-multiple-option ').hasText(this.intl.t('fs.common.saas'))

	});
});
