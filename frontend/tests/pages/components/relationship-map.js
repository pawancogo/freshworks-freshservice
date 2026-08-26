import {
	create,
	isVisible,
	collection,
	hasClass,
	clickable,
	attribute,
	triggerable,
	fillable,
	text
} from 'ember-cli-page-object';

import formFields from "freshservice/tests/pages/components/utils/form-fields";
import { getter } from 'ember-cli-page-object/macros';
import { typeInSearch, clickTrigger } from 'ember-power-select/test-support/helpers'

// map elements
let mapNodes = '[data-test-id=map-nodes]';
let mapLinks = '[data-test-id=map-link]';
let containerSvg = '[data-test-id=relationship-map-svg]';
let mapTooltip = '[data-test-id=map-tooltip]';

//Level Change elements
let mapSettingsButton = '[data-test-id=map-settings-btn]';
let mapSettingsDd = '[data-test-id=map-type-dd]';
let mapLoadingIndicator = '[data-test-id=map-loading-indicator]';

let name = '[data-test-id=node-name]';
let type = '[data-test-id=node-type]';
let icon = '[data-test-id=node-icon]';
let boundingBox = '[data-test-id=node-box]';
let nodeLink = '[data-test-id=node-link]';
let incidentCount = '[data-test-id=incident-count]';

// zoom interactions
let resetBtn = '[data-test-id=reset]';
let zoomInBtn = '[data-test-id=zoom-in]';
let zoomOutBtn = '[data-test-id=zoom-out]';
let panContainer = '[data-test-id=pan-container]';

//Node Hover Tooltip Elements
let hoverTooltip = '[data-test-id=node-hover-actions]';
let viewRelationshipMapButton = '[data-test-id=view-relationship-map]';
let viewNodeDetailsButton = '[data-test-id=view-node-details]';
let detailsModal = '[data-test-id=details-modal-header]';
let addModal = '[data-test-id=add-modal-header]';
let viewAddModalButton = '[data-test-id=view-add-modal]';
let openIncidentCount = '[data-test-id=hovered-node-open-incidents]';

// Map add sidepane
let addRelationshipTable = '[data-test-id=add-relationship-table] .lt-row';
let checkBoxCell = '[data-test-id=check-box-cell]';
let assetName = '[data-test-id=asset-name]';
let addRelationshipSubmit = '[data-test-id=relationship-add-submit]';
let relationshipTypeDropdown = '[data-test-field-name=relationship-type-wrapper]';
let relationshipDropdownOptions = '[data-test-field-name=relationship-type-wrapper] .ember-power-select-option';
let relationshipTypeName = '[data-test-id=rel-name]';
let entitySubNodeTypeDropdown = '[data-test-field-name=subEntityType]';
let prevButton = '[data-test-id=pageNavPrev]';
let nextButton = '[data-test-id=pageNavNext]';
let nodeSearchBox = '[data-test-id=relationship-node-search]';

//user details
let locationName = '[data-test-id=location-name]';
let userEmail = '[data-test-id=user-email-id]';
let reportingManager = '[data-test-id=reporting-manager]';

//Asset details
let assetState = '[data-test-id=asset-state]';
let usedBy = '[data-test-id=used-by]';
let managedBy = '[data-test-id=managed-by]';
let assetImpact = '[data-test-id=asset-impact]';

//Dept details
let departmentHead = '[data-test-id=department-head]';
let primeUser = '[data-test-id=prime-user]';

//Unresolved issues
let issueName = '[data-test-id=issue-name]';
let userName = '[data-test-id=user-name]';
let startDate = '[data-test-id=start-date]';
let endDate = '[data-test-id=end-date]';
let changesTabNav = '[data-test-id=unresolved-issue-tabs] .changes-tab.tabs__item__nav';
let changesCardContainer = '[data-test-id=changes-tab-content] [data-test-id=cards-container]';
let ticketsCardContainer = '[data-test-id=tickets-tab-content] [data-test-id=cards-container]';

export default create({
	//elements
	containerSvg: containerSvg,
	clickMapSettingsButton: clickable(mapSettingsButton),
	navigateToPrevPage: clickable(prevButton),
	navigateToNextPage: clickable(nextButton),
	routeMapToCurrentNode: clickable(viewRelationshipMapButton),
	viewNodeDetails: clickable(viewNodeDetailsButton),
	viewAddModal: clickable(viewAddModalButton),
	isMapTooltipVisible: hasClass("tooltip-active", mapTooltip),

	// dom exists - fields
	isSvgVisible: isVisible(containerSvg),
	isMapSettingsDdVisible: isVisible(mapSettingsDd),
	isMapLoadingIndicatorVisible: isVisible(mapLoadingIndicator),
	isRelDetailsModalVisible: isVisible(detailsModal),
	viewAddModalVisible: isVisible(addModal),

	// zoom actions
	reset: clickable(resetBtn),
	zoomIn: clickable(zoomInBtn),
	zoomOut: clickable(zoomOutBtn),

	mapTransform: attribute('transform', panContainer),

	mapScale: getter(function () {
		let regExp = /scale\((.*)\)/;
		return parseInt(regExp.exec(this.mapTransform)[1]);
	}),

	isHoverTooltipVisible: isVisible(hoverTooltip),

	mapTranslate: getter(function () {
		let regExp = /\(([^)]+)\)/;
		return regExp.exec(this.mapTransform)[1];
	}),

	rootNodeTranslate: getter(function () {
		let regExp = /\(([^)]+)\)/,
			stringCoordinates = regExp.exec(this.nodes[0].transform)[1], // eg: stringCoordinates = "100.112, 100.112"
			roundedCoordinates = stringCoordinates.split(',').map(coordinate => Math.round(parseInt(coordinate))); // roundedCoordinates = [100,100]

		return roundedCoordinates;
	}),

	async searchRelationshipType(term) {
		await clickTrigger(relationshipTypeDropdown);
		await typeInSearch(term);
	},

	searchNode: fillable(nodeSearchBox),

	// collections
	nodes: collection(mapNodes, {
		name: text(name),
		type: text(type),
		incidentCount: text(incidentCount),
		boxRadius: attribute('rx', boundingBox),
		iconName: attribute('href', icon),
		transform: attribute('transform'),
		isIncidentCountDisplayed: isVisible(incidentCount),

		// drag interactions
		startDrag: triggerable('mousedown', boundingBox, {
			// define the starting point of drag
			eventProperties: {
				clientX: 0,
				clientY: 0,
			}
		}),

		dragToPosition: triggerable('mousemove', boundingBox, {
			// define the point to which dragged
			eventProperties: {
				clientX: 100,
				clientY: 100,
			}
		}),

		stopDrag: triggerable('mouseup', boundingBox),
		hasActiveClass : hasClass('active',boundingBox),
		showHoverTooltip: triggerable('mouseover', boundingBox),
	}),

	// Add relationship
	assetsList: collection(addRelationshipTable, {
		selectRow: clickable(checkBoxCell),
		assetName: text(assetName)
	}),

	isSubEntityTypeDropdownVisible: isVisible(entitySubNodeTypeDropdown),

	// unresolved issue cards
	ticketCards: collection(ticketsCardContainer, {
		userName: text(userName),
		issueName: text(issueName)
	}),

	changeCards: collection(changesCardContainer, {
		userName: text(userName),
		issueName: text(issueName),
		startDate: text(startDate),
		endDate: text(endDate)
	}),

	//User details
	locationNameValue: text(locationName),
	reportingManagerValue: text(reportingManager),
	userEmailValue: text(userEmail),

	//asset details
	assetStateValue: text(assetState),
	usedByValue: text(usedBy),
	managedByValue: text(managedBy),
	assetImpactValue: text(assetImpact),
	openIncidentCount: text(openIncidentCount),

	//dept details
	departmentHeadValue: text(departmentHead),
	primeUserValue: text(primeUser),

	relationshipDropdownOptions: collection(relationshipDropdownOptions, {
		name: text(relationshipTypeName)
	}),

	addRelationship: clickable(addRelationshipSubmit),
	selectChangeTab: clickable(changesTabNav),

	links: collection(mapLinks,{
		mouseHover	: triggerable('mouseover', nodeLink),
		mouseOut	: triggerable('mouseout', nodeLink),
		hasActiveClass : hasClass('active')

	}),
	formUtils: formFields,
});
