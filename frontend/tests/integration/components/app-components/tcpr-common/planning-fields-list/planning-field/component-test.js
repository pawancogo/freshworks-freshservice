import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { setProperties } from '@ember/object';
import { render, waitFor } from '@ember/test-helpers';

import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { setupFroalaEditor } from 'freshservice/tests/lib/test-helpers/setup-froala-editor';

import { MODULE_CONFIG } from 'freshservice/constants/problems/module-config';
import { MODULE_PLANNING_FIELDS } from 'freshservice/constants/common/planning-fields';

import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';

// fixtures
import problemPlanningFields from 'freshservice/mirage/fixtures/problem-planning-fields';

// pages
import PlanningFieldPageObj from 'freshservice/tests/pages/components/app-components/tcpr-common/planning-fields';

module('Integration | Component | app-components/tcpr-common/planning-fields-list/planning-field', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);
	setupFroalaEditor(hooks);

	this.renderComponent = async () => {
		await render(hbs `
			{{!-- template-lint-disable block-indentation --}}
			<AppComponents::TcprCommon::PlanningFieldsList::PlanningField
				@permissions         = {{this.permissions}}
				@parentModel         = {{this.parentModel}}
				@parentModule        = {{this.parentModule}}
				@field               = {{this.field}}
				@model               = {{this.model}}
			/>
		`);
	};

	this.getComponentProps = async function (store, config = {}) {
		// parent model
		let parentModel = config.parentModel;
		let parentModule = MODULE_CONFIG.module;
		// field config
		let field = MODULE_PLANNING_FIELDS[parentModule][config.fieldIndex || 0];
		field.fieldState = { editable: true, hidden: false };

		return {
			permissions: { canEdit: true },
			parentModule,
			field,
			parentModel: await store.findRecord(parentModule, parentModel.id, { include: 'requester' }),
			model: await store.peekAll(`${parentModule}-planning-field`).find(x => x.name === field.fieldName),
			...config
		}
	}

	hooks.beforeEach(async function() {
		this.parentModel = this.server.create(MODULE_CONFIG.module);
		this.store = this.owner.lookup('service:store');
		this.store.pushPayload({ problem_planning_fields: problemPlanningFields });
	});

	hooks.afterEach(async function() {
		this.store.unloadAll(MODULE_CONFIG.module);
		this.owner.destroy('service:store');
	});

	test('Should render module planning field', async function(assert) {
		setProperties(this, await this.getComponentProps(this.store, {
			fieldIndex: 1,
			parentModel: this.parentModel
		}));

		await this.renderComponent();

		assert.equal(PlanningFieldPageObj.planningField.titleText, this.intl.t(this.field.title), 'Planning field has title');
		assert.equal(PlanningFieldPageObj.planningField.descText, this.model.descriptionText, 'Planning field has description');
		assert.equal(PlanningFieldPageObj.planningField.attachmentsCount, this.model.attachments.length, 'Planning field has attachment');
	});

	test('Should not show attachments section if there are no attachments', async function(assert) {
		setProperties(this, await this.getComponentProps(this.store, {
			parentModel: this.parentModel
		}));

		await this.renderComponent();

		assert.equal(this.model.attachments.length, 0, 'Problem Cause has 0 attachments');
		assert.notOk(PlanningFieldPageObj.planningField.attachmentsCount, 'Attachments section should not be shown when there are no attachments');
	});

	test('Should delete attachment if user has permissions to edit', async function(assert) {
		this.server.delete('/api/_/attachments/:id', {}, 204);

		setProperties(this, await this.getComponentProps(this.store, {
			fieldIndex: 1,
			parentModel: this.parentModel
		}));

		await this.renderComponent();

		assert.ok(PlanningFieldPageObj.planningField.attachmentDeleteBtnExists,'Planning field attachment has delete btn');
		await PlanningFieldPageObj.planningField.triggerDeleteAttachment();
		await PlanningFieldPageObj.confirmSubmit();
		assert.equal(PlanningFieldPageObj.planningField.attachmentsCount, this.model.attachments.length, 'Attachment deleted successfully');
	})

	test('Should not show action buttons if user does not have permissions to edit', async function(assert) {
		setProperties(this, await this.getComponentProps(this.store, {
			parentModel: this.parentModel,
			permissions: {
				canEdit: false
			}
		}));

		await this.renderComponent();

		assert.notOk(PlanningFieldPageObj.planningField.editActionExists, 'Planning field does not have edit btn');
		assert.notOk(PlanningFieldPageObj.planningField.attachmentDeleteBtnExists, 'Planning field does not have delete btn');
		assert.notOk(PlanningFieldPageObj.planningField.attachmentDeleteBtnExists, 'Planning field attachment does not have delete btn');
	})

	test('Should allow delete planning field if user has edit permission', async function(assert) {
		const successToaster = spyFlashMessage('success');

		setProperties(this, await this.getComponentProps(this.store, {
			parentModel: this.parentModel
		}));

		await this.renderComponent();

		assert.ok(PlanningFieldPageObj.actionButtons.deleteActionExists, 'Delete planning field btn is shown');
		await PlanningFieldPageObj.actionButtons.triggerDeleteAction();
		await PlanningFieldPageObj.confirmSubmit();
		assert.ok(successToaster.calledOnceWithExactly(this.intl.t(this.field.deleteSuccessMsg)));
	})

	test('Should handle error cases for delete fail', async function(assert) {
		this.server.delete('/api/_/:module/:module_id/planning-fields/:planning_field_type', {}, 403);

		const failureToaster = spyFlashMessage('danger');

		setProperties(this, await this.getComponentProps(this.store, {
			parentModel: this.parentModel
		}));

		await this.renderComponent();

		await PlanningFieldPageObj.actionButtons.triggerDeleteAction();
		await PlanningFieldPageObj.confirmSubmit();
		assert.ok(failureToaster.calledOnceWithExactly(this.intl.t('fs.errors.something_went_wrong')), 'Could not delete planning field');
		assert.notOk(PlanningFieldPageObj.planningField.isEmpty, 'Planning Field deleted');
	})

	test('Should open editor on clicking edit action btn', async function(assert) {
		setProperties(this, await this.getComponentProps(this.store, {
			parentModel: this.parentModel
		}));

		await this.renderComponent();

		assert.ok(PlanningFieldPageObj.actionButtons.editActionExists, 'Edit planning field btn is shown');
		await PlanningFieldPageObj.actionButtons.triggerEditAction();
		await waitFor('.froala-editor-container .fr-element');
		assert.ok(PlanningFieldPageObj.planningField.planningFieldEditorOpen, 'Opened editor in edit mode');
		await PlanningFieldPageObj.planningEditor.triggerCancel();
		assert.notOk(PlanningFieldPageObj.planningFieldEditorOpen, 'Closed editor');
	})
});
