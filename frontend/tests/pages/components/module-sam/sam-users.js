import {
	create,
	text,
	clickable,
	isVisible,
	collection,
	value,
	property,
	fillable,
	triggerable
} from 'ember-cli-page-object';

import formFields from 'freshservice/tests/pages/components/utils/form-fields';

// actions
let addUser = '[data-test-id=add-user]';
let allocateLicense = '[data-test-id=allocate-license]';
let deAllocateLicense = '[data-test-id=deallocate-license]';
let deleteUsers = '[data-test-id=deleteUsers]';
let submitBtn = '[data-test-id=modal-submit]';
let modalClose = '[data-test-id=ember-modal-close]';
let searchInput = '[data-test-id=debounced-search-input]';
let exportBtn = '.button-export';

// filter
let filterPane = '[data-test-id=sam-user-filter]';
let filterBtnToggle = '.app-filter';

// table props
let tableRows = '[data-test-id=sam-users-table] tbody tr';
let pageNavPrev = '[data-test-id=pageNavPrev]';
let pageNavNext = '[data-test-id=pageNavNext]';
let selectAll = '[data-test-id=sam-dt-select-all] input';
let emptyTableState = '.lt-no-data';
let pageNo = '.page-nav-text';

// table cells
let name = '.user-name-cell';
let assignedDate = '.user-assigned-date-cell';
let assignedDateHeader = '[data-test-id=sam-users-table] .user-assigned-date-header';
let userNameHeader = '[data-test-id=sam-users-table] .user-name-header';
let userNameOrderDescending = '.user-name-header .custom-lt-sort-icon[data-test-id="iconDescending"]';
let userNameOrderAscending = '.user-name-header .custom-lt-sort-icon[data-test-id="iconAscending"]'

let checkBoxes = '.check-box-cell input';
let license = '.user-license-cell';

export default create({

	// clicks
	sortByAssignedDate: clickable(assignedDateHeader),
	sortByName: clickable(userNameHeader),
	navigateToNext: clickable(pageNavNext),
	navigateToPrev: clickable(pageNavPrev),
	addUser: clickable(addUser),
	allocateLicense: clickable(allocateLicense),
	deAllocateLicense: clickable(deAllocateLicense),
	confirmSubmit: clickable(submitBtn),
	selectRows: clickable(checkBoxes),
	selectAll: clickable(selectAll),
	deleteUsers: clickable(deleteUsers),
	closeModal: clickable(modalClose),

	// collection
	tableRows: collection(tableRows, {
		name: text(name),
		assignedDate: text(assignedDate),
		license: text(license),
		isSelected: property('checked', checkBoxes)
	}),

	// visible
	isTableEmpty: isVisible(emptyTableState),
	isAddUserBtnVisible: isVisible(addUser),
	isUserNameOrderAscending: isVisible(userNameOrderAscending),
	isUserNameOrderDescending: isVisible(userNameOrderDescending),


	// filter
	openFilterPane: clickable(filterBtnToggle),
	isFilterVisible: isVisible(filterPane),
	isExportVisible: isVisible(exportBtn),

	search: {
		visible: isVisible(searchInput),
		fill: fillable(searchInput),
		trigger: triggerable('keyup', searchInput),
		text: value(searchInput)
	},

	// text
	pageInfo: text(pageNo),

	// form fields
	formUtils: formFields
});
