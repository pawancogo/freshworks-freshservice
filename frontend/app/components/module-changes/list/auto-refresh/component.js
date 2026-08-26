import Component from '@glimmer/component';

import { isEmpty } from '@ember/utils';
import { throttle } from '@ember/runloop';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { addListener, removeListener } from '@ember/object/events';

export default class ModuleChangesListAutoRefreshComponent extends Component {
	@service intl;
	@service router;
	@service('sockets.change-list-auto-refresh-rts') changeAutoRefresh;

	@tracked selectedView = null;
	@tracked visible = true;

	get showAutoRefreshNotification() {
		return !isEmpty(this.changeAutoRefresh.createdChanges) || !isEmpty(this.changeAutoRefresh.updatedChanges);
	}

	get notifications() {
		let notifications = [
			{ count: this.changeAutoRefresh.createdChanges.length, label: this.createdChangeLabel },
			{ count: this.changeAutoRefresh.updatedChanges.length, label: this.updatedChangeLabel },
		];
		return notifications;
	}

	get createdChangeLabel() {
		let key = this.cardinality(this.changeAutoRefresh.createdChanges.length);
		return this.intl.t(`fs.changes.auto_refresh.created.${key}`);
	}

	get updatedChangeLabel() {
		let key = this.cardinality(this.changeAutoRefresh.updatedChanges.length);
		return this.intl.t(`fs.changes.auto_refresh.updated.${key}`);
	}

	cardinality(count) {
		return count > 1 ? 'plural' : 'singular';
	}

	@action
	onChangesUpdatedChange() {
		this.visible = true;
		if(this.changeAutoRefresh.updatedChanges.length > 0){
			throttle(this, this.args.onChangesUpdated, this.changeAutoRefresh.updatedChanges, 1000, false);
		}
	}

	@action
	hideNotification() {
		this.visible = false;
	}

	initRTS() {
		/* eslint-disable no-console */
		console.log(`initializing RTS for view, id:${this.selectedView} - name: ${this.args.selectedView.name}`);

		this.changeAutoRefresh.updateFilters(this.args.selectedView, this.args.hasSearchPlatformEnhancements);
		this.changeAutoRefresh.initializeRTSConnection();
		this.router.on('routeWillChange', this.changeAutoRefresh.resetEntities);
		addListener(this.changeAutoRefresh, 'changes::updated', this.onChangesUpdatedChange);
	}

	destroyRTS() {
	/* eslint-disable no-console */
		console.log(`destroying RTS for view, id:${this.selectedView}`);

		this.changeAutoRefresh.closeRTSConnection();
		this.router.off('routeWillChange', this.changeAutoRefresh.resetEntities);
		removeListener(this.changeAutoRefresh, 'changes::updated', this.onChangesUpdatedChange);
	}

	constructor() {
		super(...arguments);
		this.selectedView = this.args.selectedView.id;
		this.initRTS();
	}

	@action
	onViewChange() {

		// TODO: The `if` check is not necessary, as `did-update` itself will trigger only if the value is different from the previous one
		if(this.selectedView !== this.args.selectedView.id) {
			this.selectedView = this.args.selectedView.id;
			this.changeAutoRefresh.updateFilters(this.args.selectedView, this.args.hasSearchPlatformEnhancements);
		}
	}

	@action
	refreshChangeList() {
		this.args.onAutoRefreshReload();
		this.changeAutoRefresh.resetEntities();
	}

	willDestroy() {
		super.willDestroy(...arguments);
		this.destroyRTS();
	}
}
