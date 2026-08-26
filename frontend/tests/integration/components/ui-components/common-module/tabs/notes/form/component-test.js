import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { setProperties } from '@ember/object';
import { render, waitFor } from '@ember/test-helpers';

// stubs & setups
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { setupFroalaEditor } from 'freshservice/tests/lib/test-helpers/setup-froala-editor';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { setupDropbox } from 'freshservice/tests/lib/test-helpers/setup-dropbox';

// libs
import Response from 'ember-cli-mirage/response';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';

// utils
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import NotePage from 'freshservice/tests/pages/components/ui-components/common-module/tabs/notes';

async function renderComponent() {
  await render(hbs`
    <UiComponents::CommonModule::Tabs::Notes::Form
      @model={{this.model}}
      @config={{this.config}}
      @parentModel={{this.parentModel}}
      @toggleModal={{this.toggleModal}}
      @actionType={{this.actionType}}
      @callback={{this.callback}} />`
  );
}

async function getComponentProps(store, additionalConfig = {}) {
  return {
    config: {
      module: 'problem',
    },
    parentModel: await store.findRecord('problem', 1, { include: 'requester' }),
    model: await store.createRecord('note'),
    toggleModal: true,
    actionType: 'new',
    callback: function() {},
    ...additionalConfig
  }
}

module('Integration | Component | ui-components/common-module/tabs/notes/form', function(hooks) {
  setupRenderingTest(hooks);
  setupMirage(hooks);
  setupTranslations(hooks);
  setupSinonSandbox(hooks);
  setupFroalaEditor(hooks);

  hooks.beforeEach(function () {
    this.store = this.owner.lookup('service:store');
    this.server.loadFixtures('problems');
    this.server.loadFixtures('requesters');
  });

  test('Should render new note form', async function(assert) {
    setProperties(this, await getComponentProps(this.store));
    await renderComponent();
    assert.ok(NotePage.modalExists);
  });

  test('Should create note with attachments', async function(assert) {
    stubCurrentAccount({
      installedApps: {
        dropbox: '12345'
      },
    });

    let successFlash = spyFlashMessage('success');

    setProperties(this, await getComponentProps(this.store));
    await renderComponent();

    await FormFields.autocompleteSelectMultiple('notifyEmails', 'Support', '0');
    await waitFor('.froala-editor-container');
    await NotePage.fillDescription('test');

    setupDropbox([{ name: 'Test.jpg', link: 'www.dropbox.com/test.jpg' }]);
    
    await FormFields.addAttachment('test1');
    await FormFields.removeAttachment.objectAt(0).deleteFile();

    await FormFields.addDropboxAttachment();
    await FormFields.removeAttachment.objectAt(0).deleteFile();

    await FormFields.addAttachment('test2');
    await FormFields.addDropboxAttachment();
    await NotePage.createNote();
    assert.ok(successFlash.called);
  });

  test('Should throw error for create note', async function(assert) {
    this.server.post('/api/_/problems/:id/notes', () => {
      return new Response(500, {}, {});
    });

    let errorFlash = spyFlashMessage('danger');
    setProperties(this, await getComponentProps(this.store));
    await renderComponent();
    await FormFields.autocompleteSelectMultiple('notifyEmails', 'Support', '0');
    await waitFor('.froala-editor-container');
    await NotePage.fillDescription('test');
    await NotePage.createNote();

    this.server.post('/api/_/problems/:id/notes', () => {
      return new Response(500, {}, { errors: [{ detail: { code: 'invalid_value', field: 'body' } }] });
    });

    await NotePage.createNote();

    assert.ok(errorFlash.calledTwice);
  });

  test('Should edit note', async function(assert) {
    let successFlash = spyFlashMessage('success');

    this.server.create('note', 1);
    this.store.pushPayload({ note: this.server.db.notes.find(1) });
    let model = this.store.peekRecord('note', '1');
    setProperties(this, await getComponentProps(this.store, { model, actionType: 'edit' }));
    await renderComponent();

    await waitFor('.froala-editor-container');
    await NotePage.fillDescription('test1');
    await NotePage.createNote();
    assert.ok(successFlash.calledOnce);
  });
});
