import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { inject as service } from "@ember/service";
import { later } from '@ember/runloop';

const DEFAULT_CURRENT_POSITION = 2;
export default class WidgetLeaderboardComponent extends Component {
	@service intl;
	@service currentAccount;

	@tracked currentIndex = 0;
	@tracked currentPosition = DEFAULT_CURRENT_POSITION;

	categories = null;
	timeoutId = null;

	get currentWidget() {
		return this.args.widget;
	}

	get data() {
		let widget = this.currentWidget;
		let widgetData = widget && widget.widgetData;
		let keys = Object.keys(widgetData);
		if (keys.length !== 0) {
			// Case: On click existing leaderbaord widget in dashboard edit mode
			if (!isNaN(keys[0])) {
				widgetData = widgetData[keys[0]];
				keys = Object.keys(widgetData);
			}
			this.categories = keys;
			if (this.currentIndex && this.currentIndex >= this.categories.length) {
				this.currentIndex = 0;
			}
			return widgetData;
		}
		else {
			return null;
		}
	}

	get moreInfoParams() {
		if(this.currentWidget.configData.workspaceId) {
			return { workspace_id: this.currentWidget.configData.workspaceId }
		}
		return {};
	}

	get categoriesCount() {
		if (!this.data) {
			return 0;
		}
		return this.categories.length;
	}

	// Design requirements:
	// When there is only one or two cards, mark both as active.
	// When there are 3 or more cards, mark only center as active.
	get markAsActive() {
		return this.categoriesCount < 3;
	}

	get showNavigateCards() {
		return this.categoriesCount > 2;
	}

	// Carousel class computation starts
	get cardPositionClass() {
		return this.categoriesCount > 2 ? `card-position-${ this.currentPosition }` : '';
	}

	get totalCardsClass() {
		return this.categoriesCount > 2 ? 'cards-5' : `cards-${ this.categoriesCount }`;
	}

	get cardAnimationSlideClass() {
		return this.currentPosition !== 2 ? 'slide' : '';
	}
	// Carousel class computation ends

	get ariaLiveContent() {
		let card = this.carouselData[this.currentPosition];
		let category = Object.keys(card)[0];
		return this.intl.t("fs.leaderboard.aria.widget_card_live_data", {
			name: card[category].user.name,
			category: this.intl.t(`fs.leaderboard.column_header.${ category }`)
		});
	}

	// Add all entries to carousel data when the totalCategories are less than 3.
	// In this case, carousel wont be active.
	addAllData(data) {
		let widgetData = this.data;
		this.categories.forEach(function (value) {
			data.push({
				[value]: widgetData[value]
			});
		});
	}

	// Construct data array with 5 entries for carousel navigation
	get carouselData() {
		let primaryData = this.data;
		let totalCategories = this.categoriesCount;
		let data = [];
		if (!primaryData || totalCategories == 0) {
			return null;
		}
		if (totalCategories <= 2) {
			this.addAllData(data);
		}
		else {
			let categories = this.categories;
			let currentIndex = this.currentIndex;
			let index = currentIndex;
			let runningData, runningCategory;
			// Adding middle, middle + 1, middle + 2 entries to the carousel data
			for (let i = 0; i < 3; ++i) {
				if (index >= totalCategories) {
					index = 0;
				}
				runningCategory = categories[index];
				runningData = primaryData[runningCategory];
				data.push({
					[runningCategory]: runningData
				});
				++index;
			}
			// Adding middle - 2, middle - 1 entries to the carousel data
			index = currentIndex - 1;
			for (let i = 0; i < 2; ++i) {
				if (index < 0) {
					index = totalCategories - 1;
				}
				runningCategory = categories[index];
				runningData = primaryData[runningCategory];
				// Adding data to the front of the array
				data.unshift({
					[runningCategory]: runningData
				});
				--index;
			}
		}
		return data;
	}

	getIndex(isNext) {
		let index = this.currentIndex;
		if (isNext) {
			++index;
			if (index >= this.categoriesCount) {
				index = 0;
			}
		}
		else {
			--index;
			if (index < 0) {
				index = this.categoriesCount - 1;
			}
		}
		return index;
	}

	@action
	slide(toNext) {
		if (this.timeoutId) {
			return;
		}
		this.currentPosition = this.currentPosition + (toNext ? 1 : -1);
		// After the slide animation ends, have to reset carousel data.
		// Animation duration: 360ms.
		// Update aniamtion duration for leaderboard-user and slide classes as well
		this.timeoutId = later(() => {
			this.timeoutId = null;
			this.currentPosition = DEFAULT_CURRENT_POSITION;
			this.currentIndex = this.getIndex(toNext);
		}, 360);
	}

	@action
	navigate(category) {
		let leftCategoryIndex = ((this.currentIndex < 1) ? this.categoriesCount : this.currentIndex) - 1;
		this.slide(this.categories[leftCategoryIndex] !== category);
	}

}
