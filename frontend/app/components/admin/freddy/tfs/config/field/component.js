import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { task, timeout } from 'ember-concurrency';
import { API_URLS, TFS_FIELDS } from 'freshservice/constants/admin/tfs-constants';


export default class AdminTfsConfigFieldComponent extends Component {
    @service fetch;
    @service flashMessages;
    @service intl;

    tfsFields = TFS_FIELDS

    @(task(function*(value) {
        let options = {
            method: 'put',
            body: {
                "field" : this.args.field.id,
                "checked" : value
            }
        };
        yield this.fetch.request(API_URLS.TOGGLE_FIELD_URL, options).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
        });
        this.removeStatusTimer.perform();
    }).drop()) toggleTFSField;

    @(task(function*() {
        yield timeout(2000);
    }).drop()) removeStatusTimer;

    @action
    toggleField(value) {
        this.toggleTFSField.perform(value);
    }
}
