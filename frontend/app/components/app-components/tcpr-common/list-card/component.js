import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import { reads } from 'macro-decorators';
import { MODULE_CONFIG } from 'freshservice/constants/common/tcpr-common/list-card/module-config';

/**
 * ListCardComponent is responsible for rendering a list card.
 * It dynamically determines the parent path based on the provided module name.
 *
 * @class ListCardComponent
 * @extends Component
 * @param {Object} workspaces
 * @param {String} moduleName
 */
export default class ListCardComponent extends Component {
	@reads('args.cardItem') cardItem;

	@service workspaces;
	@service router;
	@service store;

	get parentPath() {
		return MODULE_CONFIG[this.args.moduleName].routeDetailsPath;
	}

	get isLinkHandlerPresent() {
		return !!this.args.onSuggestionLinkClick;
	}

	constructor() {
		super(...arguments);
		this.fetchRequester.perform();
	}

	@(task(function* () {
		if(!this.cardItem.requester?.name && this.cardItem.requesterId && (typeof this.cardItem.requesterId === 'number')) {
			let req = yield this.store.peekRecord('requester', this.cardItem.requesterId);
			if(req) {
				this.cardItem.set('requester', req);
			} else {
				let requester = yield this.store.findRecord('requester', this.cardItem.requesterId);
				if(requester) {
					this.cardItem.set('requester', requester);
				}
			}
		}
	}).drop()) fetchRequester;
}
