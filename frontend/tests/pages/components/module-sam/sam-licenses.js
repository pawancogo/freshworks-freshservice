import {
	create,
	text,
	clickable,
	isVisible,
	collection
} from 'ember-cli-page-object';

// actions
let addLicense = '[data-test-id=create-contract-link]';

// table cells
let nameHeader = '[data-test-id=sam-licenses-table] th:first-child';
let name = 'td:first-child';

// table props
let pageNavPrev = '[data-test-id=pageNavPrev]';
let pageNavNext = '[data-test-id=pageNavNext]';
let pageNo = '.page-nav-text';
let tableRows = '[data-test-id=sam-licenses-table] tbody tr';

export default create({

	// clicks
	sortByName: clickable(nameHeader),
	navigateToNext: clickable(pageNavNext),
	navigateToPrev: clickable(pageNavPrev),

	// collection
	tableRows: collection(tableRows, {
		name: text(name)
	}),

	// text
	pageInfo: text(pageNo),

	// dom visible
	isAddLicenseVisible: isVisible(addLicense)

});
