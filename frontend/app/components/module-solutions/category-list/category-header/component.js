import classic from 'ember-classic-decorator';
import { tagName } from '@ember-decorators/component';
import { inject as service } from '@ember/service';
import Component from '@ember/component';
import { task } from 'ember-concurrency';
import { action, get } from '@ember/object';

const PER_PAGE = 300;

@classic
@tagName('')
export default class CategoryHeader extends Component {
    @service store;
    @service solutions;
    @service currentAccount;
    @service currentUser;

    isCategoryExpanded = false;
		canDragSortCategories = true;

    popperOptions = {
		modifiers: {
			computeStyle: {
				enabled: false
			},
			applyStyle: {
				enabled: true,
				fn: (data) => {
					this.setTooltipPosition(data);
				}
			}
		}
	};

    get categoryName() {
        return get(this, `category.translations.${this.currentLanguage}.name`) || this.category.name;
    }

	get canShowDragHandle() {
		return this.canDragSortCategories && this.currentUser.hasAbilities(['manage_solutions']);
	}

    init() {
		super.init(...arguments);

		if(this.solutions.selectedCategoryId === this.category.id ){
			this.getFoldersTask.perform({ id: this.solutions.selectedCategoryId });
		}
	}

    @(task(function* () {
		this.toggleProperty('isCategoryExpanded');

		if(this.isCategoryExpanded){
			yield this.store.query('folder', {
				category_id: this.category.id,
				per_page: PER_PAGE
			});
		}

	}).drop()) getFoldersTask;

    @action
    getFolders(category) {
        this.getFoldersTask.perform(category);
    }

    @action
	setTooltipPosition(tooltipAttr) {
		let trigger = tooltipAttr.instance.reference;
		let content = tooltipAttr.instance.popper;

		let { top, left, width} = trigger.getBoundingClientRect();

		content.style.left = `${left + width - 13}px`;
		content.style.top = `${top - 15}px`;
	}
}
