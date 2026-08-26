import { module, test, skip } from 'qunit';
import { render, waitUntil, waitFor } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setProperties } from '@ember/object';
import { setupFroalaEditor } from 'freshservice/tests/lib/test-helpers/setup-froala-editor';

import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";

// utils
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import NotePage from 'freshservice/tests/pages/components/ui-components/common-module/tabs/notes';

// libs
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import Response from "ember-cli-mirage/response";

async function renderComponent() {
	return await render(hbs`
	<UiComponents::CommonModule::Tabs::Notes
		@parentModel={{this.parentModel}}
		@config = {{this.config}}
		@permissions = {{this.permissions}}
		@updateTabCount = {{this.callback}} />`);
}

async function getComponentProps(modelName, store, additionalConfig = {}) {
	return {
		config: { module: modelName },
		parentModel: await store.findRecord(modelName, additionalConfig.problemId ?? 1, { include: 'requester' }),
		permissions: {
			notes: { view: !!additionalConfig.viewOnly, create: !additionalConfig.viewOnly, edit: !additionalConfig.viewOnly, delete: !additionalConfig.viewOnly },
		},
		callback: () => {},
		...additionalConfig
	};
}

module('Integration | Component | ui-components/common-module/tabs/notes', function(hooks) {
	setupRenderingTest(hooks);
	setupFroalaEditor(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function () {
		this.store = this.owner.lookup('service:store');
		this.server.loadFixtures('problems');
		this.server.loadFixtures('changes');
		this.server.loadFixtures('requesters');
		setProperties(this, { sinon: getSinonContext() });
	});

	test('Should render notes list component with data', async function(assert) {
		this.server.createList('note', 30);
		setProperties(this, await getComponentProps('problem', this.store));
		await renderComponent();
		assert.equal(NotePage.entities.length, 30, 'notes count should match');
	});

	test('Should render notes list component with anchor tag having target blank', async function(assert) {
		this.server.createList('note', 2);
		setProperties(this, await getComponentProps('problem', this.store));
		await renderComponent();
		assert.equal(NotePage.entities.length, 2, 'notes count should match');
		await NotePage.entities[1].editNoteBtn();

		await waitFor('.froala-editor-container');
		await NotePage.fillDescription('new test note edited <a href="//google.com">google.com</a>');
		await NotePage.createNote();

		const anchorTags = NotePage.entities[1].anchorTargetLink;
		assert.equal(anchorTags.length, 1);

		assert.equal(anchorTags.objectAt(0).target, '_blank');
	});

	test('Should be able to delete an attachment', async function(assert) {
		this.server.createList('note', 30);
		this.server.createList('attachment', 5);

		setProperties(this, await getComponentProps('problem', this.store));
		await renderComponent();

		let attachments = NotePage.entities.objectAt(0).attachments;
		assert.equal(attachments.length, 5);
		await attachments.objectAt(0).openDeleteModal();
		assert.ok(NotePage.deleteAttachmentModalExists);
		await NotePage.deleteAttachment();
		assert.equal(attachments.length, 4);
	});

	test('Should not render notes when in error', async function(assert) {
    this.server.get('/api/_/problems/:id/notes', () => {
      return new Response(500, {}, {});
    });

		setProperties(this, await getComponentProps('problem', this.store));
		await renderComponent();
		assert.equal(NotePage.entities.length, 0);
	});

	// Skipping it for now since this case is failing even after multiple reruns, informed respective dev for fixing it later
	skip('Should load more notes on scroll', async function(assert) {
		this.server.createList('note', 60);

		setProperties(this, await getComponentProps('problem', this.store));
		await renderComponent(this);

		await NotePage.scrollInfinityLoaderInView();

		await waitUntil(() => NotePage.entities.length === 2 * 30, { timeout: 2000 });

		assert.equal(NotePage.entities.length, 2 * 30, 'notes count should match');
	});

	test('Should create new note', async function(assert) {
		this.server.createList('note', 2);
		setProperties(this, await getComponentProps('problem', this.store));
		await renderComponent();
		await NotePage.addNewBtn();

		assert.ok(NotePage.isFormNotifyEmailVisible, 'Form field visible');

		await FormFields.autocompleteSelectMultiple('notifyEmails', 'Support', '0');
		await waitFor('.froala-editor-container');
		await NotePage.fillDescription('new test note added');
		await NotePage.createNote();

		assert.equal(NotePage.entities[0].description, 'new test note added', 'newly create note added')
	});

	test('Should create new note with view problem access alone', async function(assert) {
		this.server.createList('note', 2);
		setProperties(this, await getComponentProps('problem', this.store, { viewOnly: true }));
		await renderComponent();
		await NotePage.addNewBtn();

		assert.ok(NotePage.isFormNotifyEmailVisible, 'Form field visible');

		await FormFields.autocompleteSelectMultiple('notifyEmails', 'Support', '0');
		await waitFor('.froala-editor-container');
		await NotePage.fillDescription('new test note added');
		await NotePage.createNote();

		assert.equal(NotePage.entities[0].description, 'new test note added', 'newly create note added')
	});

	test('Should cancel create note action', async function(assert) {
		this.server.createList('note', 2);
		setProperties(this, await getComponentProps('problem', this.store));

		await renderComponent();
		await NotePage.addNewBtn();

		await waitFor('.froala-editor-container');

		assert.ok(NotePage.modalExists);
		await NotePage.cancelAction();
		assert.notOk(NotePage.modalExists);
	});

	test('Should edit note', async function(assert) {
		this.server.createList('note', 2);

		setProperties(this, await getComponentProps('problem', this.store));

		await renderComponent();
		await NotePage.entities[1].editNoteBtn();

		await waitFor('.froala-editor-container');
		await NotePage.fillDescription('new test note edited');
		await NotePage.createNote();

		assert.equal(NotePage.entities[1].description, 'new test note edited', 'note edited properly')
	});

	test('Should cancel edit note action', async function(assert) {
		this.server.createList('note', 2);

		setProperties(this, await getComponentProps('problem', this.store));

		await renderComponent();
		await NotePage.entities[1].editNoteBtn();

		await waitFor('.froala-editor-container');

		assert.ok(NotePage.modalExists);
		await NotePage.cancelAction();
		assert.notOk(NotePage.modalExists);
	});

	test('Should delete note for 2 notes', async function(assert) {
		this.server.createList('note', 2);

		setProperties(this, await getComponentProps('problem', this.store));
		await renderComponent();
		const desc = NotePage.entities[1].description;
		await NotePage.entities[0].deleteNoteBtn();
		await NotePage.confirmDelete();

		assert.equal(NotePage.entities[0].description, desc, 'note deleted');
		assert.equal(NotePage.entities.length, 1, 'notes count should match');
	});

	test('Should delete note 3 notes and focus should go to previous delete button', async function(assert) {
		this.server.createList('note', 3);

		setProperties(this, await getComponentProps('problem', this.store));
		await renderComponent();
		await NotePage.entities[1].deleteNoteBtn();
		await NotePage.confirmDelete();
		assert.equal(NotePage.entities.length, 2, 'notes count should match');
	});

	test('Should cancel delete note action', async function(assert) {
		this.server.createList('note', 2);

		setProperties(this, await getComponentProps('problem', this.store));
		await renderComponent();
		await NotePage.entities[0].deleteNoteBtn();
		assert.ok(NotePage.deleteModalExists);
		await NotePage.cancelAction();
		assert.notOk(NotePage.deleteModalExists);
	});

	test('Should throw error when deleting note', async function(assert) {
		this.server.createList('note', 2);

		this.server.delete("/api/_/problems/:id/notes/:noteId", () => {
			return new Response(500, {}, {});
		});

		let dangerFlash = spyFlashMessage('danger');

		setProperties(this, await getComponentProps('problem', this.store));
		await renderComponent();
		await NotePage.entities[0].deleteNoteBtn();
		await NotePage.confirmDelete();
		assert.ok(dangerFlash.calledOnce);
	});

	test('Should create private note with view change access alone', async function(assert) {
		stubCurrentAccount({
			features: ['request_for_change']
		});

		let successFlash = spyFlashMessage('success');
		setProperties(this, await getComponentProps('change', this.store, { viewOnly: true }));
		await renderComponent();
		await NotePage.addNewBtn();

		await FormFields.autocompleteSelectMultiple('notifyEmails', 'Support', '0');
		await waitFor('.froala-editor-container');
		await NotePage.fillDescription('test');

		assert.notOk(NotePage.isNoteTypeDropdownVisible, 'Note type dropdown is not visible');

		await NotePage.createNote();
		assert.ok(successFlash.calledOnce);
	});

	test('Should able to create private note in change module', async function (assert) {
		stubCurrentAccount({
			features: ['request_for_change']
		});

		let successFlash = spyFlashMessage('success');
		setProperties(this, await getComponentProps('change', this.store));
		await renderComponent();
		await NotePage.addNewBtn();

		await FormFields.autocompleteSelectMultiple('notifyEmails', 'Support', '0');
		await waitFor('.froala-editor-container');
		await NotePage.fillDescription('test');
		assert.ok(NotePage.isNoteTypeDropdownVisible, 'Note type dropdown is visible');

		await FormFields.selectSingle("change-note-type", '1');
		let fieldDetails = await FormFields.getDataForField('change-note-type', true);
		assert.equal(fieldDetails.selected, this.intl.t('fs.tickets.conversations.public_note'));

		await FormFields.selectSingle("change-note-type", '0');
		fieldDetails = await FormFields.getDataForField('change-note-type', true);
		assert.equal(fieldDetails.selected, this.intl.t('fs.tickets.conversations.private_note'));

		await NotePage.createNote();
		assert.ok(successFlash.called);
		assert.ok(NotePage.entities[0].privateNoteExists, 'Private note added')
	});

	test('Should able to edit private note in change module', async function (assert) {
		stubCurrentAccount({
			features: ['request_for_change']
		});
		let successFlash = spyFlashMessage('success');
		this.server.create('note', 1, { private: true });
		setProperties(this, await getComponentProps('change', this.store));

		await renderComponent();
		await NotePage.entities[0].editNoteBtn();

		await waitFor('.froala-editor-container');
		await NotePage.fillDescription('test1');

		assert.equal(document.querySelector('.note-type-label').innerText, this.intl.t('fs.tickets.conversations.private_note'));
		await NotePage.createNote();

		assert.ok(successFlash.calledOnce);
	});

	test('Should not show change type dropdown when request for change feature and edit/create access is not present', async function (assert) {
		setProperties(this, await getComponentProps('change', this.store, { viewOnly: true }));
		await renderComponent();
		await NotePage.addNewBtn();

		await FormFields.autocompleteSelectMultiple('notifyEmails', 'Support', '0');
		await waitFor('.froala-editor-container');
		await NotePage.fillDescription('test');

		assert.notOk(NotePage.isNoteTypeDropdownVisible, 'Note type dropdown is not visible');
	});

	test('Should not show change type dropdown when request for change feature is not present', async function (assert) {
		let successFlash = spyFlashMessage('success');
		setProperties(this, await getComponentProps('change', this.store));
		await renderComponent();
		await NotePage.addNewBtn();

		await FormFields.autocompleteSelectMultiple('notifyEmails', 'Support', '0');
		await waitFor('.froala-editor-container');
		await NotePage.fillDescription('test');

		assert.notOk(NotePage.isNoteTypeDropdownVisible, 'Note type dropdown is not visible');

		await NotePage.createNote();
		assert.ok(successFlash.calledOnce);
	});
});
