import {
	create,
	text,
	clickOnText,
	visitable,
	isVisible,
	collection,
	clickable,
	property,
	count,
} from 'ember-cli-page-object';

import formFields from 'freshservice/tests/pages/components/utils/form-fields';
import progressChart from 'freshservice/tests/pages/components/ui-components/progress-chart';

//banner
let integrationBanner = '[data-test-id=details-integration-banner]';
let appNameInBanner = '[data-test-id=app-name-banner]';
let helptext = '[data-test-id=help-text]';

// tabs
let detailsTab = '[data-test-id=software-details-tabs]';
let detailsUrl = '/applications/:id';

// actions
let descShowMoreBtn = '[data-test-id=desc-show-more]';
let fullDesc ='[data-test-id=full-desc]';

let deleteBtn = '[data-test-id=deleteSoftware]';
let deleteSubmit = '.sam-delete-modal [data-test-id=modal-submit]';

let editBtn = '[data-test-id=edit-software]';

let enableInsightToggle = '[data-test-id=enable-insight-toggle] .ember-checkbox';

// properties tab
let softwareName = '[data-test-id=software-name]';
let status = '[data-test-id=status]';
let type = '[data-test-id=application_type] .property_value span';
let notes = '[data-test-id=notes] .property_value span';
let manufacturer = '[data-test-id=manufacturer] .property_value a';

// Allocation overview / Usage overview
let highchartsRoot = '.highcharts-root';
let totalCount = '.highcharts-title';
let pieSlice = '.highcharts-series path'; 
let firstSectionLabel = '.highcharts-data-label:first-child span';
let secondSectionLabel = '.highcharts-data-label:nth-child(2) span';
let comingSoonWrapper = '[data-test-id=coming-soon-wrapper]';

// License overview
let contractValue = '[data-test-id=total-value-wrapper] .value';
let expDate = '[data-test-id=expiry-date-wrapper] .value';
let expLabel = '[data-test-id=expiry-date-wrapper] .text';

// App Data visualisation
let leftCol = '[data-test-id=left-col]';
let rightCol = '[data-test-id=right-col]';
let viewMoreButton = '[data-test-id=plan-metric-view-more]';
let leftProgressBars = '[data-test-id=left-col] [data-test-id=progress-bar]';
let rightProgressBars = '[data-test-id=right-col] [data-test-id=progress-bar]';
let graphItemWrapper = '[data-test-id=graph-item-wrapper]';
let licenseMetricProgressBars = '.license-plan-metric-modal [data-test-id=graph-item-wrapper]';
let licenseMetricSidePane = '.license-plan-metric-modal';
let moreOptions = '[data-test-id="more-options"]';
let softwareMoveButton = '[data-test-id="sam-move-button"]';

// Workspace visualisation
let workspaceWrapper = '[data-test-id="workspace-wrapper"]';
let worksapceLogo = '[data-test-id="workspace-wrapper"] [data-test-id="ws-logo"]';
let workspaceName = '[data-test-id="workspace-name"]';

export default create({

	// clicks
	selectTabs: clickOnText(detailsTab),
	delete: clickable(deleteBtn),
	confirmDelete: clickable(deleteSubmit),
	descShowMore: clickable(descShowMoreBtn),
	toggleInsight: clickable(enableInsightToggle),
	viewMoreButton: clickable(viewMoreButton),
	clickMoreOption: clickable(moreOptions),
	edit: clickable(editBtn),

	// visitable
	visit: visitable(detailsUrl),

	// collections
	leftProgressBars: collection(leftProgressBars),
	rightProgressBars: collection(rightProgressBars),
	graphItems: collection(graphItemWrapper),
	
	// counts
	licenseMetricProgressBars: count(licenseMetricProgressBars),

	// visible
	isViewMoreDescVisible: isVisible(descShowMoreBtn),
	isFullDescVisible: isVisible(fullDesc),
	isChartVisible: isVisible(highchartsRoot),
	isComingSoonSectionVisible: isVisible(comingSoonWrapper),
	isRightColVisible: isVisible(rightCol),
	isLeftColVisible: isVisible(leftCol),
	isIntegrationBannerVisible: isVisible(integrationBanner),
	isViewMoreButtonVisible: isVisible(viewMoreButton),
	isLicenseSidePaneVisible: isVisible(licenseMetricSidePane),
	isWorkspaceWrapperVisible: isVisible(workspaceWrapper),
	isWorkspaceLogoVisible: isVisible(worksapceLogo),
	isWorkspaceNameVisible: isVisible(workspaceName),
	isMoveSoftwareButtonVisible : isVisible(softwareMoveButton),


	// texts
	nameText: text(softwareName),
	statusText: text(status),
	typeText: text(type),
	notesText: text(notes),
	totalCount: text(totalCount),
	firstSectionLabel: text(firstSectionLabel),
	secondSectionLabel: text(secondSectionLabel),
	contractValueText: text(contractValue),
	manufacturerText: text(manufacturer),
	expDateText: text(expDate),
	expLabelText: text(expLabel),
	nameTextInBanner: text(appNameInBanner),
	userBasedTextInBanner: text(helptext),

	isInsightEnabled: property("checked", enableInsightToggle),

	// form fields
	formUtils: formFields,

	// progress chart
	progressChart: progressChart,
	pieSlice: pieSlice
});
