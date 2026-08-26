import Component from '@glimmer/component';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { reads } from 'macro-decorators';
import { task } from 'ember-concurrency';
import { handleFormFailure } from 'freshservice/utils/clients/common';
import { CLIENT_STATES } from 'freshservice/constants/clients/common';

export default class AddTagsComponent extends Component {

    @service store;
    @service flashMessages;
    @service intl;
		@service('clients') clientsService;
    @tracked contact;
    @tracked showEditTags = false;
    @tracked clonedTags = [];
    @tracked hasTagCharacterLimitError = false;

		@reads('args.client') client;

		get canManageContacts() {
			return this.clientsService.canManageContacts && CLIENT_STATES[this.client?.state] === 'active';
		}

    constructor() {
        super(...arguments);
        this.getContactDetails.perform();
    }

    @task(function* () {
        this.contact = yield this.store.peekRecord(
            'requester',
            this.args.contactId,
            {
                adapterOptions: {
                    clientId: this.client.id,
                },
            }
        );
        this.clonedTags = [...this.contact.tags];
    }) getContactDetails;

    @task(function* () {
        try {
            yield this.contact.save({
                adapterOptions: {
                    clientId: this.client.id,
                },
            });
            this.clonedTags = [...this.contact.tags];
            this.showEditTags = false;
            this.hasTagCharacterLimitError = false;
        } catch (err) {
            handleFormFailure(this.flashMessages, this.intl, err);
        }
    }) saveTags;

    @action
    updateTags(model, fieldName, tags) {
        if (tags.any(tag => tag.value.length > 50)) {
            this.hasTagCharacterLimitError = true;
            return;
        }
        this.contact.set('tags', tags);
        this.hasTagCharacterLimitError = false;
    }

    @action
    removeTag(tag) {
        this.contact.set('tags', this.contact.tags.filter(tagItem => tagItem.value !== tag.value));
        this.saveTags.perform();
    }

    @action
    cancelTags() {
        this.contact.set('tags', this.clonedTags);
        this.showEditTags = false;
        this.hasTagCharacterLimitError = false;
    }

    get isSubmitDisabled() {
        return this.hasTagCharacterLimitError || this.saveTags.isRunning;
    }

    @action
    focusOnTagsInput(element) {
        // <FormFields::AutoComplete> autofocus is not working if multiple select is enabled, so we manually focus the input
        element?.querySelector('input')?.focus();
    }
}
