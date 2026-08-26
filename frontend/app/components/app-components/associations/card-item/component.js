import Component from '@glimmer/component';

import { action } from '@ember/object';
import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { reads } from "macro-decorators";

export default class AppComponentsAssociationsCardsItem extends Component {
	@tracked requesterInfoLoaded = false;
	@reads('args.config.propAccessorPaths') propAccessorPaths;
	@service store;

  get overdueDateTime() {
    return this.model.plannedEndDate || this.model.dueBy;
  }

  get targetUrl() {
		const modelIdKey = this.propAccessorPaths?.modelIdKey || 'id';
		return `${this.args.config.urlBasePath}/${this.model[modelIdKey]}`;
	}

	get model() {
		return this.args.model;
	}

	get statusText() {
		const statusTextKey = this.propAccessorPaths?.statusTextKey;
		if(statusTextKey) {
			return this.model[statusTextKey];
		}

		return this.model.statusNameText || this.model.statusName || this.model.poStatus;
	}

	get canPerformAction() {
		if(this.args.model?.permissions && ('can_detach_association' in this.args.model?.permissions)) {
			return this.args.model.permissions.can_detach_association ? null : 'disabled';
		}

		return null;
	}

	get itemTitle() {
		const itemTitleKey = this.propAccessorPaths?.itemTitleKey;
		if(itemTitleKey) {
			return this.model[itemTitleKey];
		}

		return this.model.subject || this.model.name;
	}

	@action
	isEntityClosed() {
		return this.args.config?.isEntityClosed?.(this.model) || false;
	}

	@action
	canDetach() {
		return this.args.config.showDeleteBtn;
	}

	constructor() {
		super(...arguments);
		this.fetchRequester.perform();
	}

	@(task(function* () {
		if(this.model.requesterId && (typeof this.model.requesterId === 'number')) {
			let req = yield this.store.peekRecord('requester', this.model.requesterId);
			if(req) {
				this.model.set('requester', req);
				this.requesterInfoLoaded = true;
			} else {
				yield this.store.findRecord('requester', this.model.requesterId)
				.then((req) => {
					this.model.set('requester', req);
					this.requesterInfoLoaded = true;
				}).catch((err) => {
					/* eslint-disable no-console */
					console.error(err);
					this.requesterInfoLoaded = true;
				});
			}
		}
	}).drop()) fetchRequester;
}
