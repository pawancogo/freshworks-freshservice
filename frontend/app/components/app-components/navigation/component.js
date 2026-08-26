import Component from '@glimmer/component';
import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';

const TOOLTIP_DELAY = 300;

export default class AppQuickActionsNavigationComponent extends Component {
	@service intl;
	@service flashMessages;

	@tracked nextItem;
	@tracked previousItem;

	tooltipDelay = TOOLTIP_DELAY;

	get model() {
		return this.args.model;
	}

	constructor() {
		super(...arguments);
		/*
			If delayInitialization is set to true, we will de-prioritize 
			the fetchAdjacentItems API call so that the component can be
			rendered without any bottleneck in the first place. 
		*/
		if(this.args.delayInitialization) {
			setTimeout(() => {
				this.initializeAdjacentItems();
			}, 0);
		} else {
			this.initializeAdjacentItems();
		}
	}

	initializeAdjacentItems() {
		this.fetchAdjacentItems.perform().then(() => {
			if(this.args.shortcutsService) {
				this.args.shortcutsService.context = {
					navigateNextPage: () => this.nextItem && this.args.navigateItem?.(this.nextItem, 'nextItemClick'),
					navigatePrevPage: () => this.previousItem && this.args.navigateItem?.(this.previousItem, 'previousItemClick')
				};
			}
		});
	}

	@(task(function* () {
		yield this.model
			.adjacentItems()
			.then((resp) => {
				if (resp) {
					const { nextItem, previousItem } = this.args.getAdjacentItems(resp);
					this.previousItem = previousItem;
					this.nextItem = nextItem;
				}
			})
			.catch(() => {
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			});
	}).drop())
	fetchAdjacentItems;

	@action
	reloadAdjacentItemsComponent() {
		this.fetchAdjacentItems.perform();
	}
}
