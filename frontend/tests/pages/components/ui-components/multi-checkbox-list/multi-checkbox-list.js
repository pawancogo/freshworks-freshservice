import {
	create,
	is,
	isVisible,
	clickable
} from 'ember-cli-page-object';

const loader = ".loader-container .ember-loader";
const selectAllCheckbox = ".ui-component-check-box  #select-all-checkbox";
const firstCardCheckBox = ".checkbox-list-container table tbody tr:nth-of-type(1) .card .ui-component-check-box .ember-checkbox";
const loadMoreBtn = ".checkbox-list-container table .load-more-btn"

export default create({
		isLoaderVisible: isVisible(loader),
		clickSelectAllCheckbox: clickable(selectAllCheckbox),
		isSelectAllCheckboxSelected: is(':checked', selectAllCheckbox),
		selectFirstCardCheckBox: clickable(firstCardCheckBox),
		isFirstCardCheckboxSelected: is(':checked',firstCardCheckBox),
		clickLoadMoreBtn: clickable(loadMoreBtn)
});
