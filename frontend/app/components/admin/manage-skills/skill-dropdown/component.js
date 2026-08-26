import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { task, timeout } from 'ember-concurrency';
import InfinityModel from 'ember-infinity/lib/infinity-model';
import { DEBOUNCE_TIMEOUT, PER_PAGE } from 'freshservice/constants/admin/manage-skills';

export const ExtendedSkillsInfinityModel = InfinityModel.extend({
	canLoadMore: true,
	afterInfinityModel(skills) {
		this.canLoadMore = skills.meta?.has_next || false;
	}
});

export default class AdminManageSkillsSkillDropdownComponent extends Component {
	@service infinity;

	@tracked skillsOptions = null;
	@tracked selectedSkills = [];

	constructor() {
		super(...arguments);
		this.searchSkillsTask.perform();
	}

	get skillDropdownOptions() {
		return this.skillsOptions?.filter((skill) => !this.args.excludeSkillIds.includes(skill.id)) || [];
	}

	get skillAsInfinityModel() {
		return this.searchSkillsTask.lastSuccessful?.value;
	}

	@(task(function* (isSearch = false, searchTerm = '') {
		if(isSearch) {
			yield timeout(DEBOUNCE_TIMEOUT);
			let dropdown = document.querySelector('.ember-power-select-options');
			if(dropdown) dropdown.scrollTop = 0;
		}

		try {
			let result = yield this.infinity.model('skill', {
				search: searchTerm || '',
				page: 1,
				per_page: PER_PAGE
			}, ExtendedSkillsInfinityModel.extend({ 
				excludeSkillIds: this.args.excludeSkillIds 
			}));
			this.skillsOptions = result;
			return result;
		} catch (error) {
			this.skillsOptions = [];
			return [];
		}
	}).restartable())
	searchSkillsTask;

	@action
    onDropdownOpen() {
		// Reset skills options when dropdown is opened
        this.skillsOptions = null;
    }

	@action
	loadMoreSkillsTask(config) {
		if(config.canLoadMore) {
			// update page count
			config.extraParams.page = config.currentPage + 1;
			this.infinity.infinityLoad(config);
		}
	}

	@action
	updateSelection(selectedSkills, select) {
		if(!selectedSkills.length) {
			this.skillsOptions = null;
		}
		this.selectedSkills = selectedSkills || [];
		// Notify parent of selection change
		this.args.onSelectionChange?.(this.args.skillTypeConfig.type, this.selectedSkills);
		select.actions.search('');
	}

	@action
	handleInput(term) {
		if (!term || term.trim() === '') {
			// clear list immediately when search box is cleared
			this.skillsOptions = null;
		}
	}

	willDestroy() {
		super.willDestroy(...arguments);
		if (this.skillsOptions) {
			this.infinity.infinityModels.removeObject(this.skillsOptions);
		}
	}
}