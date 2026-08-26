import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { task } from 'ember-concurrency';
import { reads } from 'macro-decorators';
import { handleException } from 'freshservice/utils/roles-utils';
import { workspaceIdFromUrl } from 'freshservice/utils/document-template';
import { PER_PAGE, DEFAULT_PAGE } from 'freshservice/constants/admin/document-templates/linked-service-items-modal';

export default class AdminDocumentTemplatesLinkedServiceItemsModalComponent extends Component {
    @service fetch;
    @service intl;
    @service flashMessages;
    @service currentAccount;

    workspaceId = workspaceIdFromUrl();

    @tracked linkedServiceItems;
    @tracked paginationInfo;
    @reads('args.documentTemplate') documentTemplate;

    constructor() {
        super(...arguments);
        if (this.documentTemplate) {
            this.fetchLinkedServiceItems.perform();
        }
    }

    @(task(function* (page = DEFAULT_PAGE) {
        yield this.fetch.request(`ws/${this.workspaceId}/admin/document_templates/${this.documentTemplate.id}/catalog_items?page=${page}&per_page=${PER_PAGE}`)
            .then(response => {
                this.linkedServiceItems = response.catalog_items;
                this.paginationInfo = {
                    page,
                    "per_page": PER_PAGE,
                    "total_entries": response.meta.total_entries,
                };
            })
            .catch((e) => {
                handleException({
                    errors: e.errors || [],
                    fallbackLocaleKey: 'fs.errors.something_went_wrong',
                    flashMessages: this.flashMessages,
                    intl: this.intl
                });
            });
    })) fetchLinkedServiceItems;

    @action
    onPageChange(page) {
        this.fetchLinkedServiceItems.perform(page);
    }
}