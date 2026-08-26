import Component from '@glimmer/component';
import { set, action } from '@ember/object';
import { task } from 'ember-concurrency';
import { tracked } from "@glimmer/tracking";
import { setNotifiers, setUser, getAllRequesters, getRequesterIds } from 'freshservice/utils/collab-widget';
import { inject as service } from '@ember/service';

export default class CommunicationDetails extends Component {
	@service store;
	@service intl;

    @service('agents-groups') agentsGroups;

	@tracked communicationDetails = {};
	@tracked avatarUrl = '';

	constructor() {
		super(...arguments);
		this.communicationsInfo.perform(this.args.communicationId);
	}

	get imageAndDescription() {
		let message = this.communicationDetails.message;
		var doc = new DOMParser().parseFromString(message, "text/html");
		return {
			bannerImage: doc.querySelector('#banner-identifier'),
			description: this.removeBannerImage(doc)
		}
	}

	get notifiers() {
		return this.communicationDetails?.notifiers || [];
	}

	removeBannerImage(doc) {
		doc.querySelector('#banner-identifier')?.remove();
		return doc.getElementsByTagName('html')[0].innerHTML;
	}

	@(task(function* (communicationId) {
			this.communicationDetails = yield this.store.findRecord('email-communication', communicationId, {
					adapterOptions: this.args.adapterOptions,
					reload: true
			});
			let allRequesters = yield getAllRequesters(this.store, getRequesterIds([this.communicationDetails]));
			set(this.communicationDetails, 'notifiers', []);
			setNotifiers(this.communicationDetails, this.agentsGroups, allRequesters, this.intl);
			setUser(this.communicationDetails, this.agentsGroups, this.intl);
			this.avatarUrl = !this.communicationDetails.sender.forgottenUser ? yield this.agentsGroups.getAvatarUrl.perform(this.communicationDetails.sender.id) : '';
	}).restartable()) communicationsInfo;

	@action
	cancelModal() {
		this.args.onCloseModal();
	}

}