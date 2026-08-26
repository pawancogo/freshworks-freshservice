import ModuleViewShowController from 'freshservice/Class/controllers/module-view-show';
import { MODULE_CONFIG, EMPTY_STATE_CONFIG } from 'freshservice/constants/clients/module-config';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';

export default class ClientsViewShowController extends ModuleViewShowController {
	
	queryParams = ['showExportModal', 'exportModalType']

	@tracked showExportModal;
	@tracked exportModalType;

	constructor() {
		const options = {
			moduleConfig: MODULE_CONFIG,
			emptyStateConfig: EMPTY_STATE_CONFIG,
		};
		super(options, ...arguments);
	}

	@action
	closeExportModal() {
		this.showExportModal = null;
		this.exportModalType = null;
	}

	@action
	openExportModal(modalType = null) {
		this.showExportModal = true;
		this.exportModalType = modalType;
	}
}
