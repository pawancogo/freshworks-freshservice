import Component from '@glimmer/component';
import { action } from '@ember/object';
import {inject as service} from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { ENTITY_TYPES } from 'freshservice/constants/devops';

// legacy/ember flash message mapping
const TYPE_MAPPING = {
	error: 'danger'
}

export default class ModuleChangesDetailsTabsDevopsComponent extends Component {
	entityTypes = ENTITY_TYPES;

	@tracked selectedFilter = this.filterOptions[0];

	@tracked entityMode;
	@tracked entityType;

	@service router;
	@service intl;
	@service currentUser;
	@service flashMessages

	get params() {
		let route = this.router?.currentRoute;
		let isIframe = route?.queryParams?.iframe;
		return isIframe ? route?.queryParams : { iframe: isIframe, changeId: route?.parent?.params?.change_id }
	}

	get filterOptions() {
		return [
			{ model: '', title: "fs.devops.all_items" },
			...ENTITY_TYPES
		]
	}

	get canEdit() {
		return this.currentUser.hasAbility('edit_changes') && !this.args.parentModel.deleted;
	}

	@action
	hideEntity(entity) {
		if(!this.selectedFilter.model)
			return false;
		return entity.model !== this.selectedFilter.model;
	}

	@action
	onFilterUpdate(choice, dropdown) {
		this.selectedFilter = choice;
		dropdown?.actions?.close();
	}

	@action
	openSideModal(mode, type, dropdown) {
		dropdown?.actions?.close();
		const { iframe } = this.params;
		if(iframe) {
			this.args.openModalInIframe(mode, type);
		} else {
			this.entityMode = mode;
			this.entityType = type;
		}
	}

	@action
	showToasterMsg(msg, type) {
		if(!this.flashMessages[type]) {
			type = TYPE_MAPPING[type];
		}

		this.flashMessages[type](msg);
	}

	@action
	closeModal() {
		this.entityMode = null;
		this.entityType = null;
	}
}
