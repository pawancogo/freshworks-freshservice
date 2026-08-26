import Component from '@glimmer/component';
import { A } from '@ember/array';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';

export default class ModuleWorkloadsHeaderEntityTypeFilterComponent extends Component {
	@service intl;
	@service currentUser;
	@service currentAccount;
	@service('workload') workloadService;

	@tracked selectedEntities = A([]);

	get isIndeterminate() {
		return (this.selectedEntities.get('length') !== 0) && (!this.isAllOptionSelected);
	}

	get isAllOptionSelected() {
		return this.selectedEntities.get('length') === this.totalAllowedEntities;
	}

	get entityChoices() {
		return this.workloadService.getAllowedEntityTypes();
	}

	get totalAllowedEntities() {
		return this.entityChoices.length;
	}

	constructor() {
		super(...arguments);
		this.setQueryEntityFilters();
	}

	@action
	setQueryEntityFilters() {
		this.selectedEntities.clear();
		this.selectedEntities.pushObjects(this.args.entity_filters.split(','));
		this.args.setFilterState(!this.isAllOptionSelected);
	}

	@action
	toggleAllOptions(event) {
		this.selectedEntities.clear();
		if (event.target.checked) {
			this.selectedEntities.pushObjects(this.entityChoices.map(entity => entity.value));
		} else {
			this.selectedEntities.pushObjects([]);
		}
	}

	@action
	updateEntity(entity) {
		if (this.selectedEntities.includes(entity)) {
			this.selectedEntities.removeObject(entity);
		} else {
			this.selectedEntities.pushObject(entity)
		}
	}

	@action
	resetEntity(dropdown) {
		this.args.setFilterState(false);
		this.selectedEntities.clear();
		this.selectedEntities.pushObjects(this.entityChoices.map(entity => entity.value));
		this.args.doFilter(dropdown, this.selectedEntities);
	}

	@action
	applyEntity(dropdown) {
		this.args.setFilterState(!this.isAllOptionSelected);
		this.args.doFilter(dropdown, this.selectedEntities);
	}
}
