import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { setProperties } from '@ember/object';
import { render, click, waitFor, settled } from '@ember/test-helpers';

import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { setupFroalaEditor } from 'freshservice/tests/lib/test-helpers/setup-froala-editor';

import { MODULE_CONFIG } from 'freshservice/constants/problems/module-config';
import { MODULE_PLANNING_FIELDS } from 'freshservice/constants/common/planning-fields';

import problemPlanningFields from 'freshservice/mirage/fixtures/problem-planning-fields';
import changePlanningFields from 'freshservice/mirage/fixtures/change-planning-fields';

import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';

import PlanningField from 'freshservice/tests/pages/components/app-components/tcpr-common/planning-fields';

const MOCK_FORM_DATA = {
	description: 'Create Content',
};

module('Integration | Component | app-components/tcpr-common/planning-fields-list', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);
	setupFroalaEditor(hooks);

	this.renderComponent = async () => {
		await render(hbs`
			{{!-- template-lint-disable block-indentation --}}
			<AppComponents::TcprCommon::PlanningFieldsList
				@permissions         = {{this.permissions}}
				@parentModel         = {{this.parentModel}}
				@parentModule        = {{this.parentModule}}
				@title               = {{this.title}}
			/>
	`);
	};

	this.getComponentProps = async (store, config = {}) => {
		return {
			permissions: {
				canEdit: true
			},
			parentModule: config.parentModule,
			parentModel: await store.findRecord(config.parentModule, config.entity.id, { include: 'requester' }),
			...config
		}
	}

	hooks.beforeEach(async function() {
		this.store = this.owner.lookup('service:store');
		this.moduleFields = this.owner.lookup('service:module-fields');
	});

	hooks.afterEach(async function() {
		this.store.unloadAll(MODULE_CONFIG.module);
		this.owner.destroy('service:store');
	});

	// 1. Problem module
	test('Should render module planning fields list for problem module', async function(assert) {
		this.store.pushPayload({ problem_planning_fields: problemPlanningFields });

		setProperties(this, await this.getComponentProps(this.store, {
			parentModule: 'problem',
			entity: this.server.create('problem'),
			title: this.intl.t('fs.problems.details.analysis.title')
		}));

		await this.renderComponent();

		let planningFields = MODULE_PLANNING_FIELDS[this.parentModule];

		assert.dom(`.${this.parentModule}-planning .title`).hasText(this.intl.t(`fs.${this.parentModule}s.details.analysis.title`), 'Planning field list title is present');
		assert.dom('.planning-field').exists({ count: planningFields.length },'3 planning fields(Root cause, Impact, Symptoms) are present');
	});

	// 2. Change module
	test('Should render module planning fields list for change module', async function(assert) {
		this.server.fieldsConfig = {
			renderCustomFields: true,
			overrideFieldConfig: {
				custom_dropdown: { choices: [{ id: 1, value: 'test', label: 'test', display_id: 1 }] }
			}
		};

		await this.moduleFields.fetchModuleFields.perform('change');

		setProperties(this, await this.getComponentProps(this.store, {
			parentModule: 'change',
			entity: this.server.create('change'),
			title: this.intl.t('fs.changes.details.planning.title')
		}));

		await this.renderComponent();

		assert.dom(`.${this.parentModule}-planning .title`).hasText(this.intl.t(`fs.${this.parentModule}s.details.planning.title`), 'Planning field list title is present');

		// 4 default fields & 2 custom field
		assert.dom('.planning-field').exists({ count: 4+2 },'6 planning fields(Reason, Impact, Plan, Backout plan, 2 custom planning fields) are present');
	});

	// 3. Create
	test('Should create a planning field entry', async function(assert) {
		const successFlash = spyFlashMessage('success');

		await this.moduleFields.fetchModuleFields.perform('change');

		setProperties(this, await this.getComponentProps(this.store, {
			parentModule: 'change',
			entity: this.server.create('change')
		}));

		await this.renderComponent();

		await click('.planning-field-empty');
		await waitFor('.froala-editor-container');
		await PlanningField.planningEditor.fillDescription(MOCK_FORM_DATA.description);
		await PlanningField.planningEditor.triggerSave();
		assert.ok(successFlash.calledOnce);
	});

	// 4.Manipulate state from mkp
	test('Should be able to disable/hide/show planning section from MKP interface method', async function(assert) {
		this.store.pushPayload({ change_planning_fields: changePlanningFields });

		this.server.fieldsConfig = { renderCustomFields: true };

		await this.moduleFields.fetchModuleFields.perform('change');

		setProperties(this, await this.getComponentProps(this.store, {
			parentModule: 'change',
			entity: this.server.create('change'),
			title: this.intl.t('fs.changes.details.planning.title')
		}));

		let marketplaceAdapter = this.owner.lookup('service:marketplaceAdapter');

		// Out of 6 planning fields - 2 are empty and 4 have values.
		await this.renderComponent();

		// All 6 are in enabled state to start with
		assert.dom('.planning-fields-container .planning-field .empty-container button.disabled-desc').doesNotExist('All the empty planning fields are enabled');
		assert.dom('.planning-fields-container .planning-field .entity-card.disabled-desc').doesNotExist('All the planning fields with values are enabled');

		// 1. Disable all
		marketplaceAdapter.triggerAction('change', 'disable', {field: 'planningFields'});
		await settled();
		assert.dom('.planning-fields-container .planning-field .empty-container button.disabled-desc').exists({ count: 2 }, '2 empty planning fields are disabled');
		assert.dom('.planning-fields-container .planning-field .entity-card.disabled-desc').exists({ count: 4 }, '4 planning fields which has values are also disabled');

		// 2. Hide all
		marketplaceAdapter.triggerAction('change', 'hide', {field: 'planningFields'});
		await settled();
		assert.dom('.planning-fields-container').doesNotExist('All 6 planning fields are hidden');

		// 3. Show all
		marketplaceAdapter.triggerAction('change', 'show', { field: 'planningFields' });
		await settled();
		assert.dom('.planning-fields-container .planning-field').exists({ count: 4 + 2 }, 'All 6 planning fields are shown');

		this.owner.destroy('service:marketplaceAdapter');
	});
});
