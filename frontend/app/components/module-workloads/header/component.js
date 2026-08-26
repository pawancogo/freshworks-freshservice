import Component from '@glimmer/component';
import { action } from "@ember/object";
import { task } from 'ember-concurrency';
import { tracked } from "@glimmer/tracking";
import { inject as service } from '@ember/service';

export default class ModuleWorkloadsHeaderComponent extends Component {
	@service flashMessages;
	@service currentAccount;
	@service store;
	@service fetch;
	@service('workload') workloadService;

	@tracked showUnassignedItemSlider = false;
	@tracked settings;
	@tracked isFilterActive = false;

	get disableFilter() {
		return this.workloadService.isAvailableHoursViewSelected(this.args.model.effort_view);
	}

	@task(function* () {
		try {
			let wlmSettings = yield this.fetch.request('workload/settings', false);
			this.settings = wlmSettings.workload_settings.allocation_levels;
		} catch {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}).restartable() getWorkloadSettings;

	@action
	onEntityTypeFilter(dropdown, selectedEntities) {
		dropdown.actions.close();
		this.args.applyEntity(selectedEntities);
	}

	@action
	setFilterState(state) {
		this.isFilterActive = state;
	}

	@action
	resetFilter() {
		this.args.applyEntity(this.workloadService.allowedEntities);
	}

	@action
	toggleUnassignedItemsSlider(value) {
		this.showUnassignedItemSlider = value;
	}

	@action
	prev() {
		if (this.args.enablePrevNav) {
			this.args.toggleTimeline(-1);
		}
	}

	@action
	next() {
		this.args.toggleTimeline(1);
	}
}
