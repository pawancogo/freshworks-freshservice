import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { MODULE_URLS } from 'freshservice/utils/common';
import { task } from 'ember-concurrency';

const FETCH_FIELDS_URL = "ticket_field_suggester/fetch_fields";

export default class AdminTfsConfigComponent extends Component {
    @service fetch;
    @service flashMessages;
    @service intl;
		@service currentAccount;

    adminHomeUrl  = `/${MODULE_URLS.admin_home}`;

    get breadcrumbs() {
		return  [
			{
			    title: this.intl.t("fs.common.freddy"),
			    testId: 'freddy-title',
			    linkToPjax: {
			        transitionTo: {
			            name: "admin.freddy-features.index"
                    }
                }
			},
			{
				title: this.intl.t("fs.tfs.title"),
				testId: 'tfs-title'
			}
		];
	}

    constructor() {
        super(...arguments);
        this.loadModelData.perform();
    }

    @(task(function*() {
        let response = yield this.fetch.request(FETCH_FIELDS_URL, {}).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
        });
        this.model = response;
    }).drop()) loadModelData;
}
