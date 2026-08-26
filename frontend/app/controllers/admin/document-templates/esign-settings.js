import MarketplaceAppsController from '../marketplace/apps';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { GALLERY_PREREQUISITE_URL } from 'freshservice/constants/admin/marketplace';

export default class EsignSettingsController extends MarketplaceAppsController {
	@service flashMessages;
	@service intl;
	@service fetch;
	appEventCbk;

	@action
	onAppSelect(app, appEventCbk) {
		this.name = app.name;
		this.id = app.id;
		this.route = 'app';
		this.setupGalleryView();
		this.appEventCbk = appEventCbk;
	}

	_marketplaceEventHandler(data) {
		let {
			event_type: eventType
		} = data;

		// update cache to reflect updated esign data from app gallery
		this.fetch.request(GALLERY_PREREQUISITE_URL, { method: 'PUT' });

		if (['install', 'update', 'delete'].includes(eventType)) {
			this.flashMessages.success(this.intl.t(`fs.module_admin.document_templates.esign_settings.app_status.${eventType}`, { app_name: this.name }));
			// Delay needed to ensure MKP cache is cleared before calling callback
			setTimeout(() => {
				this.appEventCbk?.();
			}, 1000);
		}
	}
}
