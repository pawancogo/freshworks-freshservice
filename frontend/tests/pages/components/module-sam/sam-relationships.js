import {
    create,
    text,
    attribute,
    isVisible,
    collection,
    triggerable,
    clickable,
} from 'ember-cli-page-object';


// Buttons
let addNewRelationship = '[data-test-id=add-new-relationship]';
let listViewToggleButton = '[data-test-id=list-view]';
let mapViewToggleButton = '[data-test-id=map-view]';
let nodeDeleteButton = '[data-test-id=delete-node-btn]';
let mapFullPageNavigateBtn = '[data-test-id=navigate-full-map-view]';
let modalDeleteConfirmBtn = '.relationship-delete-modal [data-test-id=modal-submit]'

// Not Found Page
let relationshipNotFoundPage = '[data-test-id=empty-state-wrapper]';

// Relationship List View
let relationshipListTable = '[data-test-id=relationship-list-table]';
let relationshipListRows = '[data-test-id=relationship-row]';
let relationshipTypeName = '[data-test-id=relationship-type-name]';
let relationshipEntityLink = '[data-test-id=entity-link]';

// Visibility
let isAddNewRelationshipVisible = '.relationship-add-modal';
let isMapView = '[data-test-id=relationship-map-view]';
let mapNodeConnector = '[data-test-id=pan-container] [data-test-id=map-links]';
let isRelationshipDeleteModalVisible = '.relationship-delete-modal';

export default create({
    // selectors
    mapNodeConnector: mapNodeConnector,

    // clickables
    addNewRelationship: clickable(addNewRelationship),
    listViewToggleButton: clickable(listViewToggleButton),
    mapViewToggleButton: clickable(mapViewToggleButton),
    nodeDeleteButton: clickable(nodeDeleteButton),
    modalDeleteConfirmBtn: clickable(modalDeleteConfirmBtn),
    // collections
    relationshipListTable: collection(relationshipListTable, {
        name: text(relationshipTypeName),
        rows: collection(relationshipListRows, {
            links: collection(relationshipEntityLink),
        })
    }),
    // triggers
    onRelationshipRowHover: triggerable('mouseover', relationshipListRows),
    // attributes
    entityLink: attribute('href', relationshipEntityLink),
    mapFullPageNavigateBtn: attribute('href', mapFullPageNavigateBtn),

    // visibility
    isRelationshipNotFoundPageVisible: isVisible(relationshipNotFoundPage),
    isAddNewRelationshipVisible: isVisible(isAddNewRelationshipVisible),
    isListView: isVisible(relationshipListTable),
    isMapView: isVisible(isMapView),
    isRelationshipDeleteModalVisible: isVisible(isRelationshipDeleteModalVisible),
});