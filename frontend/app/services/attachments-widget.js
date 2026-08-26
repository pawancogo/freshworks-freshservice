import Service, { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { task } from 'ember-concurrency';

export default class AttachmentsWidgetService extends Service {
	@service store;
    @service currentAccount;

    @tracked storageApps;

    @task(function*() {
		if (!this.storageApps) {
			this.storageApps = yield this.store.findAll('storage-app');
		}
	}) loadStorageApps;

	@task(function*({ attachmentsPayload }) {
		// Load storage apps and attachments in parallel
		const response = yield Promise.allSettled([
			this.loadStorageApps.perform(),
			this.store.query('attachment', attachmentsPayload)
		]);

		const attachments = response[1].value;

		// Map `storageMeta.storage_app_id` -> storageApp record
		attachments.forEach((attachment) => {
			const storageAppId = attachment?.storageMeta?.storage_app_id;
			if (storageAppId) {
				const storageApp = this.store.peekRecord('storage-app', storageAppId);
				attachment.set('storageApp', storageApp);
			}
		});

		return attachments;
	}) getAttachmentsList;
}
