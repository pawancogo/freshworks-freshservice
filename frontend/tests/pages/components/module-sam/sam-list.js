import {
	clickable,
	fillable,
	create,
	isVisible,
	hasClass,
	text,
	collection,
	visitable,
	isPresent,
	attribute,
	value,
	triggerable
} from 'ember-cli-page-object';

import formFields from 'freshservice/tests/pages/components/utils/form-fields';

// table props
let tableHeaders = '[data-test-id=sam-list-table] th';
let tableRows = '[data-test-id=sam-list-table] tbody tr';
let pageNavPrev = '[data-test-id=pageNavPrev]';
let pageNavNext = '[data-test-id=pageNavNext]';
let emptyTableState = '.lt-no-data';
let noSoftwareState = '[data-test-id=no-software-found]';

// table cells - cannot use data-test-id as currently table plugin does not support test ids
let checkBoxes = '.check-box-cell input';
let name = '.software-name-cell span';
let softwareName = '.software-name-cell';
let syncStatus = '.sync-status';
let statusIcon = `${syncStatus} .status-icon`;
let hoverCard = `.sync-status-hover-tooltip`;
let status = '.inline-status-trigger .ember-power-select-selected-item';
let category = '.software-list-category';
let manufacturer = '.software-manufacturer-cell';
let managedBy = '.software-managed-by';
let avatarInitial = '.avatar__initial';
let nameWithImage = '.software-name-value';
let dataTableLink = '.data-table-link';
let nameHeader = '.software-name-header';
let contractColumn = '.contract-value-cell';

// filter
let filterBtn = '[data-test-id=sam-app-filter]';
let applyFilterBtn = '[data-test-id="btn-filter-apply"]';
let resetFilterBtn = '[data-test-id="btn-filter-reset"]';
let filterSidepane = '[data-test-id=list-filter]';

// form actions
let categorySubmit = '[data-test-id=modal-submit]';
let exportBtn = '.button-export';

// access denied issues
let accessDeniedError = '[data-test-id=access-denied-error]';

// bulk action buttons
let selectAll = '[data-test-id=sam-dt-select-all] input';
let assignCategoryBtn = '[data-test-id=assignSoftwareCategory]';
let clearCategorySelection = '[data-test-field-name=assign-category-dd] .ember-power-select-clear-btn';
let categoryPlaceholder = '[data-test-field-name=assign-category-dd] .ember-power-select-placeholder';
let addCategoryOptionBtn = '[data-test-field-name=assign-category-dd] .add-option-item';

// fields
let searchField = '[data-test-id=sam-dt-search-field]';
let input = 'input';

// insights
let insightsButton = '[data-test-id=software-insights]';
let insightDismissBtn = '[data-test-id=dismiss-insight]';
let activeCardsContainer = '[data-test-id=software-insight-tabs] .tabs__content__pane.active [data-test-id=cards-container]';

//Dashboard Cards
let dashboardCards = '[data-test-id=sam-dashboard-cards]';
let currentSpendCard = '[data-test-id=currentSpend-card]';
let potentialSavingsCard = '[data-test-id=potentialSavings-card]';
let discoveredView = '[data-test-id=discovered-view-cards]';
let listView = '[data-test-id=list-view-cards]';
let discoveredCard = '[data-test-id=discovered-card]';
let discoveredCardValue = '[data-test-id=discovered-card-value]';
let managedCard = '[data-test-id=managed-card]';
let moveToReviewButton = '[data-test-id=move-to-review]';


// insight tabs
let tabs = '[data-test-id=software-insight-tabs] .tabs__items .tabs__item';
let operationalTab = '[data-test-id=software-insight-tabs] a.operational-tab';
let compliancesTab = '[data-test-id=software-insight-tabs] a.compliances-tab';
let usageTab = '[data-test-id=software-insight-tabs] a.usage-tab';
let emptyStateForOperational = '[data-test-id=operational-empty-state]';
let emptyStateForCompliances = '[data-test-id=compliances-empty-state]';
let emptyStateForUsage = '[data-test-id=usage-empty-state]';
let cardSoftwareName = '#compliances-insight-container .cards-container .content .software-name';
let cardSoftwareCategory = '#compliances-insight-container .cards-container .content .software-category';
let activeTabTitle = '[data-test-id=software-insight-tabs] .tabs__item__nav.active .tab-title';
let viewBackBtn = '[data-test-id="view-back-btn"]';

// sync status hover card
const hoverView = '.sync-status-hover-view'
const hoverCardBadge = hoverView + ' .ember-badge';
const viewDetailsUrl = hoverView + ' .view-details';
const hoverCardBody = hoverView + ' .sync-status-hover-view-body';
const hoverCardFooter = hoverView + ' .sync-status-hover-view-footer';


export default create({
	// visit
	visit: visitable('/applications'),
	visitAll: visitable('/applications?filter=all'),

	// collections
	tableHeaders: collection(tableHeaders),

	tableRows: collection(tableRows, {
		name: text(name),
		statusIconMouseEnter: triggerable('mouseenter', statusIcon),
		statusCardMouseLeave: triggerable('mouseleave', hoverView),
		statusIcon: attribute('class', statusIcon),
		isHoverCardVisible: isVisible(hoverCard),
		isHoverCardPresent: isPresent(hoverCard),
		hoverCard: {
			badgeClass: attribute('class', hoverCardBadge),
			badgeText: text(hoverCardBadge),
			url: attribute('href', viewDetailsUrl),
			body: text(hoverCardBody),
			footer: text(hoverCardFooter)
		},
		status: text(status),
		managedBy: text(managedBy),
		category: text(category),
		isStatusVisible: isVisible(status),
		isContractVisible: isVisible(contractColumn),
		isManagedByVisible: isVisible(managedBy),
		clickName: clickable(`${softwareName} .data-table-link`),
		clickManufacturer: clickable(`${manufacturer} .data-table-link`),
		clickManagedBy: clickable(`${managedBy} .data-table-link`)
	}),
	tabs: collection(tabs),

	// set value
	searchSoftare: fillable(searchField),

	// visible
	isTableEmpty: isVisible(emptyTableState),
	isNoSoftwareFound: isVisible(noSoftwareState),
	isAccessDeniedVisible: isVisible(accessDeniedError),
	isSelectAllVisible: isVisible(selectAll),
	isOperationalInsightEmptyStateVisible: isVisible(emptyStateForOperational),
	isCompliancesInsightEmptyStateVisible: isVisible(emptyStateForCompliances),
	isUsageInsightEmptyStateVisible: isVisible(emptyStateForUsage),

	isDashboardCardsVisible: isVisible(dashboardCards),
	isCurrentSpendCardVisible: isVisible(currentSpendCard),
	isPotentialSavingsCardVisible: isVisible(potentialSavingsCard),
	isDiscoveredViewVisible: isVisible(discoveredView),
	isListViewVisible: isVisible(listView),
	isBackBtnVisible: isVisible(viewBackBtn),
	isFilterSidepaneVisible: isVisible(filterSidepane),
	isExportVisible: isVisible(exportBtn),


	// form fields
	formUtils: formFields,

	// attributes
	activeTabCount: attribute('data-count', activeTabTitle),

	// text

	discoveredCardText: text(discoveredCardValue),
	nameWithImageText: text(nameWithImage),
	avatarInitialText: text(avatarInitial),
	categoryPlaceholderText: text(categoryPlaceholder),
	inlineStatusText: text(status),
	insightTabCard: {
		softwareName: text(cardSoftwareName),
		softwareCategory: text(cardSoftwareCategory)
	},

	// class checks
	isDisabledInput: hasClass('disabled', input),
	isOperationalTabActive: hasClass("active", operationalTab),
	isCompliancesTabActive: hasClass("active", compliancesTab),
	isUsageTabActive: hasClass("active", usageTab),

	// value
	isRowSelected: value(checkBoxes),

	//present
	isDismissPresent: isPresent(insightDismissBtn),
	isCardPresent: isPresent(activeCardsContainer),

	// clicks
	selectInput: clickable(input),
	clickDataTableLink: clickable(dataTableLink),
	selectRows: clickable(checkBoxes),
	submitCategory: clickable(categorySubmit),
	triggerCategoryModel: clickable(assignCategoryBtn),
	addCategoryOption: clickable(addCategoryOptionBtn),
	navigateToNext: clickable(pageNavNext),
	navigateToPrev: clickable(pageNavPrev),
	triggerSelectAll: clickable(selectAll),
	sortByName: clickable(nameHeader),
	clearCategorySelection: clickable(clearCategorySelection),
	triggerInsights: clickable(insightsButton),
	gotoDiscoveredView: clickable(discoveredCard),
	showManagedSoftware: clickable(managedCard),
	moveToReview:clickable(moveToReviewButton),
	clickOperationalTab: clickable(operationalTab),
	clickCompliancesTab: clickable(compliancesTab),
	clickUsageTab: clickable(usageTab),
	dismissInsight: clickable(insightDismissBtn),
	openFilterSidepane: clickable(filterBtn),
	applyFilter: clickable(applyFilterBtn),
	resetFilter: clickable(resetFilterBtn),

	// misc
	statusIconClass: attribute('class', 'svg.status-icon'),
});
