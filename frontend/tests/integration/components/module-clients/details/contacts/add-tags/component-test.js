import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupTranslations } from "freshservice/tests/lib/intl";
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import Contacts from 'freshservice/tests/pages/components/module-clients/contacts';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import FormUtils from 'freshservice/tests/pages/components/utils/form-fields';
import { A } from "@ember/array";
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { CLIENT_STATES } from 'freshservice/constants/clients/common';

const TEST_ACCOUNT = {
    accountData: {
        mode: 'msp'
    },
    features: []
};

const TEST_USER = {
    isAdmin: true,
    preferences: { task_ui_preference: 'table', shortcuts_enabled: true },
    privileges: ['manage_contacts']
};

module('Integration | Component | module-clients | details | contacts | add-tags', function (hooks) {
    setupRenderingTest(hooks);
    setupTranslations(hooks);
    setupMirage(hooks);
    setupSinonSandbox(hooks);

    async function renderComponent() {
        return render(hbs`<ModuleClients::Details::Contacts::AddTags
					@client={{this.model}}
					@contactId={{this.contactId}}
				/>`);
    }

    hooks.beforeEach(async function () {
        this.store = this.owner.lookup('service:store');
        this.store.push({
            data: {
                id: '2',
                type: 'requester',
                attributes: {
                    name: 'John Doe',
                    tags: ['msp']
                }
            }
        });
        stubCurrentAccount(TEST_ACCOUNT);
        this.currentAccount = this.owner.lookup('service:current-account');
        this.currentAccount.msp = true;
        stubCurrentUser(TEST_USER);
        this.server.loadFixtures('requesters');
    });

    test('MSP_ENV: it renders', async function (assert) {
        this.setProperties({
            model: { id: 1, state: CLIENT_STATES.active },
            contactId: 2,
        });
        this.server.get(`/api/_/requesters/:id`, (schema, request) => {
            const { id } = request.params;
            const requester = A(schema.db.requesters).findBy("id", id);
            requester.tags = ['msp'];
            return { requester };
        });
        await renderComponent();

        assert.ok(Contacts.addTagsContainer.isPresent, 'Add tags container is present');
        assert.equal(Contacts.addTagsContainer.tagsContainer.tags.length, 1, '1 tag is present');
        await Contacts.addTagsContainer.tagsContainer.tags[0].removeTag();
        assert.equal(Contacts.addTagsContainer.tagsContainer.tags.length, 0, 'Tag removed');
    });

    test('MSP_ENV: should add more tags', async function (assert) {
        const errorFlash = spyFlashMessage('danger');
        this.setProperties({
            model: { id: 1, state: CLIENT_STATES.active },
            contactId: 2,
        });
        this.server.get(`/api/_/requesters/:id`, (schema, request) => {
            const { id } = request.params;
            const requester = A(schema.db.requesters).findBy("id", id);
            requester.tags = ['msp'];
            return { requester };
        });
        await renderComponent();
        await Contacts.addTagsContainer.tagsContainer.addButton.click();
        const autocompleteResponse = [
            { "value": "tag 1" },
            { "value": "tag 2" }
        ];
        this.server.get('search/autocomplete/tags', () => {
            return { results: autocompleteResponse }
        });
        await Contacts.addTagsContainer.cancelButton.click();
        assert.equal(Contacts.addTagsContainer.tagsContainer.tags.length, 1, '1 tag is present');
        await Contacts.addTagsContainer.tagsContainer.addButton.click();
        await FormUtils.autocompleteSelectMultipleByText('tags', 'tag', 'tag 1');
        this.server.put(`/api/_/requesters/:id`, () => {}, 500);
        await Contacts.addTagsContainer.saveButton.click();
        assert.ok(errorFlash.calledOnce, 'error flash message is shown');
        this.server.put(`/api/_/requesters/:id`, (schema, request) => {
            const { id } = request.params;
            const requester = A(schema.db.requesters).findBy("id", id);
            requester.tags = ['msp', 'tag 1'];
            return { requester };
        });
        await Contacts.addTagsContainer.saveButton.click();
        assert.equal(Contacts.addTagsContainer.tagsContainer.tags.length, 2, '2 tags are present');
    });

    test('MSP_ENV: should show error on tag name more than 50 characters long', async function (assert) {
        this.setProperties({
            model: { id: 1, state: CLIENT_STATES.active },
            contactId: 2,
        });
        this.server.get(`/api/_/requesters/:id`, (schema, request) => {
            const { id } = request.params;
            const requester = A(schema.db.requesters).findBy("id", id);
            requester.tags = [];
            return { requester };
        });
        this.store.push({
            data: {
                id: '2',
                type: 'requester',
                attributes: {
                    name: 'John Doe',
                    tags: []
                }
            }
        });
        await renderComponent();
        await Contacts.addTagsContainer.tagsContainer.addButton.click();
        const autocompleteResponse = [
            { "value": "tag 1" },
            { "value": "tag 2" }
        ];
        this.server.get('search/autocomplete/tags', () => {
            return { results: autocompleteResponse }
        });
        await FormUtils.autocompleteSelectMultipleByText('tags', 'This is a huge tag that has more than fifty characters', 'add');
        this.server.put(`/api/_/requesters/:id`, () => {}, 500);
        
        assert.equal(Contacts.addTagsContainer.errorText, 't:fs.validation.custom_array_length_validation.element_max_length:("attr_name":"t:fs.common.tags:()","element_max_length":50)', 'Error message is shown for tag length');
        assert.ok(Contacts.addTagsContainer.saveButton.isDisabled, 'Save button is disabled when tag length exceeds limit');

        await Contacts.addTagsContainer.cancelButton.click();
        await Contacts.addTagsContainer.tagsContainer.addButton.click();

        this.server.put(`/api/_/requesters/:id`, (schema, request) => {
            const { id } = request.params;
            const requester = A(schema.db.requesters).findBy("id", id);
            requester.tags = ['tag 1'];
            return { requester };
        });

        await FormUtils.autocompleteSelectMultipleByText('tags', 'tag', 'tag 1');
        await Contacts.addTagsContainer.saveButton.click();
        assert.equal(Contacts.addTagsContainer.tagsContainer.tags.length, 1, '1 tag is present');
    });
});
