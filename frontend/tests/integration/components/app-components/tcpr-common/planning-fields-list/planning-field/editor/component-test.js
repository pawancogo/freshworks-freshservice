import sinon from 'sinon';

import { module, test, skip } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { setProperties } from '@ember/object';
import { render, waitFor, find } from '@ember/test-helpers';

import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { setupFroalaEditor } from 'freshservice/tests/lib/test-helpers/setup-froala-editor';
import { setupTranslations } from 'freshservice/tests/lib/intl';

import { MODULE_CONFIG } from 'freshservice/constants/problems/module-config';
import { MODULE_PLANNING_FIELDS } from 'freshservice/constants/common/planning-fields';

import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import problemPlanningFields from 'freshservice/mirage/fixtures/problem-planning-fields';

import PlanningFieldPageObj from 'freshservice/tests/pages/components/app-components/tcpr-common/planning-fields';

const MOCK_FORM_DATA = {
	description: 'Create Content',
	attachment: {
		fileName: 'demo.pdf',
		fileType: 'application/pdf'
	}
}

module('Integration | Component | app-components/tcpr-common/planning-fields-list/planning-field/editor', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupFroalaEditor(hooks);
	setupTranslations(hooks);

	this.renderComponent = async () => {
		await render(hbs `
			{{!-- template-lint-disable block-indentation --}}
			<AppComponents::TcprCommon::PlanningFieldsList::PlanningField::Editor
				@parentModule        = {{this.parentModule}}
				@parentModel         = {{this.parentModel}}
				@field               = {{this.field}}
				@model               = {{this.model}}
				@closeCb             = {{this.closeCb}}
			/>
		`)
	}

	this.getComponentProps = async function (store, config = {}) {
		// parent model
		let parentModel = config.parentModel;
		let parentModule = MODULE_CONFIG.module;
		// field config
		let field = MODULE_PLANNING_FIELDS[parentModule][config.fieldIndex || 0];
		field.fieldState = { editable: true, hidden: false, required: false, inValid: false };

		return {
			permissions: { canEdit: true },
			parentModule,
			field,
			closeCb: sinon.spy(),
			parentModel: await store.findRecord(parentModule, parentModel.id, { include: 'requester' }),
			model: await store.peekAll(`${parentModule}-planning-field`).find(x => x.name === field.fieldName),
			...config
		}
	}

	hooks.beforeEach(async function() {
		this.store = this.owner.lookup('service:store');
		this.parentModel = this.server.create(MODULE_CONFIG.module);
		this.store.pushPayload({ problem_planning_fields: problemPlanningFields });
	});

	hooks.afterEach(async function() {
		this.store.unloadAll(MODULE_CONFIG.module);
		this.owner.destroy('service:store');
	});

	test('Should be able to open empty planning field in new mode, and create a planning field description', async function(assert) {
		const successFlash = spyFlashMessage('success');

		setProperties(this, await this.getComponentProps(this.store, {
			parentModel: this.parentModel
		}));

		await this.renderComponent();

		await waitFor('.froala-editor-container');
		assert.dom('[data-test-id="planning-field-form"]').hasClass('edit', 'Editor is open in new mode');
		const editorSaveBtn = find(PlanningFieldPageObj.SELECTORS.PLANNING_EDITOR.SAVE_BTN);
		assert.ok(editorSaveBtn.disabled, 'Save button disabled when no content');
		await PlanningFieldPageObj.planningEditor.fillDescription(MOCK_FORM_DATA.description);
		assert.equal(PlanningFieldPageObj.planningEditor.descriptionValue, MOCK_FORM_DATA.description, 'Description Added');
		
		await PlanningFieldPageObj.planningEditor.clickInsertLink();
		await PlanningFieldPageObj.planningEditor.fillLink('http://www.example.com');
		await PlanningFieldPageObj.planningEditor.finishInsert();
		
		assert.notOk(editorSaveBtn.disabled, 'Save button enabled when content added');
		await PlanningFieldPageObj.planningEditor.triggerSave();
		assert.ok(successFlash.calledOnceWithExactly(this.intl.t(this.field.successMsg)), 'Successfully saved toaster message is shown');
		assert.ok(this.closeCb.calledOnce, 'Close editor callback called');
	});

	skip('Should throw error when saving a planning field', async function(assert) {
		this.server.put('/api/_/:module/:module_id/planning-fields/:planning_field_type', () => {
			return new Response(500, {}, { errors: [{ detail: { code: 'invalid_value', field: 'body' } }] });
		});

		const failureFlash = spyFlashMessage('danger');

		setProperties(this, await this.getComponentProps(this.store, {
			parentModel: this.parentModel
		}));

		await this.renderComponent();

		await waitFor('.froala-editor-container');
		await PlanningFieldPageObj.planningEditor.fillDescription(MOCK_FORM_DATA.description);
		await PlanningFieldPageObj.planningEditor.triggerSave();
		assert.ok(failureFlash.calledOnce);
	});

	test('Should show confirmation popup on clicking cancel when have any model dirty changes', async function(assert) {
		setProperties(this, await this.getComponentProps(this.store, {
			parentModel: this.parentModel
		}));

		await this.renderComponent();

		await waitFor('.froala-editor-container');
		await PlanningFieldPageObj.planningEditor.fillDescription(MOCK_FORM_DATA);
		await PlanningFieldPageObj.planningEditor.triggerCancel();
		assert.ok(PlanningFieldPageObj.planningEditor.cancelConfirmPopupExists, 'Cancel confirm popup shown');
		await PlanningFieldPageObj.confirmSubmit();
		assert.ok(this.closeCb.calledOnce, 'Close cb triggered when doing cancel');
	});

	test('Should not show cancel confirmation if no content is changed', async function(assert) {
		setProperties(this, await this.getComponentProps(this.store, {
			parentModel: this.parentModel
		}));

		await this.renderComponent();

		await waitFor('.froala-editor-container');
		await PlanningFieldPageObj.planningEditor.triggerCancel();
		assert.notOk(PlanningFieldPageObj.planningEditor.cancelConfirmPopupExists, 'Cancel confirm popup shown');
		assert.ok(this.closeCb.calledOnce, 'Close cb triggered when doing cancel without confirm popup');
	});

	test('Should not show cancel confirmation if new editor is opened and no content is inserted', async function(assert) {
		this.store.unloadAll(`${MODULE_CONFIG.module}-planning-field`);
		
		setProperties(this, await this.getComponentProps(this.store, {
			parentModel: this.parentModel
		}));

		await this.renderComponent();

		await waitFor('.froala-editor-container');
		await PlanningFieldPageObj.planningEditor.fillDescription(MOCK_FORM_DATA.description);
		await PlanningFieldPageObj.planningEditor.triggerCancel();
		assert.ok(PlanningFieldPageObj.planningEditor.cancelConfirmPopupExists, 'Cancel confirm popup shown');
	});

	test('Should show cancel confirmation if new editor is opened and some content is inserted', async function(assert) {
		this.store.unloadAll(`${MODULE_CONFIG.module}-planning-field`);
		
		setProperties(this, await this.getComponentProps(this.store, {
			parentModel: this.parentModel
		}));

		await this.renderComponent();

		await waitFor('.froala-editor-container');

		await PlanningFieldPageObj.planningEditor.triggerCancel();
		assert.notOk(PlanningFieldPageObj.planningEditor.cancelConfirmPopupExists, 'Cancel confirm popup shown');
		assert.ok(this.closeCb.calledOnce, 'Close cb triggered when doing cancel without confirm popup');
	});

	test('Should show validation error when no new content is added', async function(assert) {
		setProperties(this, await this.getComponentProps(this.store, {
			parentModel: this.parentModel
		}));

		await this.renderComponent();

		await waitFor('.froala-editor-container');
		const saveBtn = find(PlanningFieldPageObj.SELECTORS.PLANNING_EDITOR.SAVE_BTN);
		saveBtn.disabled = false;
		saveBtn.classList.remove('disabled');
		assert.notOk(saveBtn.disabled, 'Manually enabled save btn when no content is there');
		await PlanningFieldPageObj.planningEditor.fillDescription('');
		await PlanningFieldPageObj.planningEditor.triggerSave();
		assert.ok(PlanningFieldPageObj.planningEditor.descriptionValidationErrorExists, 'Required validation error shown');
	});

	test('Should be able to only update attachment in edit mode and save', async function(assert) {
		const successFlash = spyFlashMessage('success');

		setProperties(this, await this.getComponentProps(this.store, {
			parentModel: this.parentModel
		}));

		this.model.send('becomeDirty');

		await this.renderComponent();

		await waitFor('.froala-editor-container');
		const fileName = MOCK_FORM_DATA.attachment.fileName;
		const fileType = MOCK_FORM_DATA.attachment.fileType;
		await PlanningFieldPageObj.planningEditor.addAttachment({ files: [new File([fileName], fileName, { type: fileType })] })
		assert.equal(PlanningFieldPageObj.planningField.attachmentsCount, 1, 'Attachment Added');
		await PlanningFieldPageObj.planningEditor.triggerSave();
		assert.ok(successFlash.calledOnce, 'Successfully saved toaster message is shown');
	});
});
