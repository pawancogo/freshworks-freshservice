import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import PcrStorageService from 'freshservice/services/pcr-storage';
import { storageFor } from 'ember-local-storage';
import { MODULE_CONFIG } from 'freshservice/constants/clients/module-config';

export default class ClientsService extends PcrStorageService {
	@service intl;
	@service currentUser;
	@service currentAccount;
	@service store;

	@tracked isViewLoading = false;

	// common component storages
	@storageFor('sessions/module-view') moduleViewSessionStorage;

	ACC_ID = this.currentAccount.id;
	USER_ID = this.currentUser.userId;

	get canViewClients() {
		return this.currentUser.hasAbility('view_workspace');
	}

	get canManageClients() {
		return this.currentUser.hasAbility('manage_workspace');
	}

	get canViewLocations() {
		return this.currentUser.hasAbility('view_locations');
	}

	get canManageLocations() {
		return this.currentUser.hasAbility('manage_locations');
	}

	get canViewContacts() {
		return this.currentUser.hasAbility('view_contacts');
	}

	get canManageContacts() {
		return this.currentUser.hasAbility('manage_contacts');
	}

	get canDeleteContact() {
		return this.currentUser.hasAbility('delete_contact');
	}

	get canViewDepartment() {
		return this.currentUser.hasAbility('view_department');
	}

	get canManageDepartments() {
		return this.currentUser.hasAbility('manage_department');
	}

	get canDeleteDepartment() {
		return this.currentUser.hasAbility('delete_department');
	}

	getValidPerPage(targetPerPage, defaultPerPage = 30) {
		const n = Number(targetPerPage);
		return Number.isInteger(n) && n >= 1 && n <= defaultPerPage ? n : defaultPerPage;
	}

	constructor() {
		super(...arguments);
		super.setModuleConfig(MODULE_CONFIG);
	}
}
