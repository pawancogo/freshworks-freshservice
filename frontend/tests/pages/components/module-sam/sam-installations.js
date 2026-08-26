import {
	create,
	text,
	clickable,
	isVisible,
	collection,
	property
} from 'ember-cli-page-object';

import formFields from 'freshservice/tests/pages/components/utils/form-fields';

// actions
let addInstallations = '[data-test-id=add-device-link]';
let deleteInstallations = '[data-test-id=deleteInstallations]';
let submitBtn = '[data-test-id=modal-submit]';
let exportBtn = '.button-export';

// table cells
let checkBoxes = '.check-box-cell input';
let name = '.installation-name-cell';
let nameHeader = '[data-test-id=sam-installations-table] .installation-name-header';

// table props
let pageNavPrev = '[data-test-id=pageNavPrev]';
let pageNavNext = '[data-test-id=pageNavNext]';
let emptyTableState = '.lt-no-data';
let pageNo = '.page-nav-text';
let tableRows = '[data-test-id=sam-installations-table] tbody tr';
let selectAll = '[data-test-id=installation-dt-select-all] input';

export default create({

	// clicks
	sortByName: clickable(nameHeader),
	navigateToNext: clickable(pageNavNext),
	navigateToPrev: clickable(pageNavPrev),
	addInstallation: clickable(addInstallations),
	confirmSubmit: clickable(submitBtn),
	selectRows: clickable(checkBoxes),
	selectAll: clickable(selectAll),
	deleteInstallations: clickable(deleteInstallations),

	// collection
	tableRows: collection(tableRows, {
		name: text(name),
		isSelected: property('checked', checkBoxes)
	}),

	// visible
	isTableEmpty: isVisible(emptyTableState),

	// text
	pageInfo: text(pageNo),

	// form fields
	formUtils: formFields,

	// dom visible
	isAddInstallationVisible: isVisible(addInstallations),
	isExportVisible: isVisible(exportBtn)

});
