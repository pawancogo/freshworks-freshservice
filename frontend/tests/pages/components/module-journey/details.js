import { create, isVisible, collection, clickable, text, hasClass, count, isPresent, attribute } from 'ember-cli-page-object';
import { selectChoose, clickTrigger } from 'ember-power-select/test-support/helpers';
// Journey details selectors
const subjectText = '[data-test-id="subject-text"]';
const journeyTabs = '#tab-content-wrapper .multitab-navlist .multitab-navitem';
const toggleSidebarBtn = '[data-test-id="journey-actions"] [data-test-id="btn-toggle-info"]';
const firstTab = '.multitab-navlist .multitab-navitem:first-child';
const phaseList = '[data-test-id="phase-list"]';
const activityList = '[data-test-id="activity-list"]';
const journeyInfoSidebar = '[data-test-id="journey-info-sidebar"]';

// Journey owner widget selectors
const updateButton = '[data-test-id="update-journey-owner"]';
const groupSelection = '[data-test-id="group-selection"]';
const agentSelection = '[data-test-id="agent-selection"]';

const groupSelectionLabel = '[data-test-id="group-selection"] label';
const groupSelectionValue = '[data-test-id="group-selection"] .ember-power-select-selected-item';
const agentSelectionLabel = '[data-test-id="agent-selection"] label';
const agentSelectionValue = '[data-test-id="agent-selection"] .ember-power-select-selected-item';

export default create({
  // Journey details page object elements
  subjectText: text(subjectText),
  journeyTabs: collection(journeyTabs),
  toggleSidebarBtn: {
    click: clickable(toggleSidebarBtn)
  },
  firstTab: {
    isActive: hasClass('active', firstTab)
  },
  phaseList: {
    isVisible: isVisible(phaseList)
  },
  activityList: {
    isVisible: isVisible(activityList)
  },
  journeyInfoSidebar: {
    isVisible: isVisible(journeyInfoSidebar)
  },

  isPhaseListVisible: isVisible('[data-test-id="phase-list"]'),
  isActivityListVisible: isVisible('[data-test-id="activity-list"]'),
  phaseCards:  collection('[data-test-id="phase-list"] .phase-list-wrapper > .phase-card', {
    clickPhase: clickable('.phase-clickable-wrapper'),
    isSelected: hasClass('selected')
  }),

  phaseCardShimmer: collection('[data-test-id="phase-list"] .phase-list-wrapper .phase-card-shimmer'),

  phaseClickableWrapper: {
    click: clickable('[data-test-id="phase-list"] .phase-list-wrapper > .phase-card .phase-clickable-wrapper')
  },

  // Activity listing 
  allActivities: {
    isRendered: isVisible('[data-test-id="all-activities"]'),
    title: text('[data-test-id="all-activities"] .title'),
    isSelected: hasClass('selected', '[data-test-id="all-activities"].phase-card'),
  },

  selectedPhaseTitle: {
    isRendered: isPresent('[data-test-id="selected-phase-title"]'),
    text: text('[data-test-id="selected-phase-title"]')
  },
  bulkActions: {
    isRendered: isPresent('[data-test-id="bulk-actions"]')
  },

  activityTable: {
    isRendered: isPresent('[data-test-id="activity-table"]'),
    headers: {
      columnCount: count('[data-test-id="activity-table"] [data-test-id="activity-header"] .activity-cell')
    },
    rows: collection('[data-test-id="activity-table"] .activity-row', {
      activityCells: collection('.activity-cell', {
        activityCellText: text(),
        clickActivityTitle: clickable(),
      }),
      isSkipInProgress: hasClass('activity-skip_in_progress')
    })
  },

  // Journey info widget
  journeyInfoWrapper: {
    scope: '[data-test-id="journey-info-wrapper"]',
    isRendered: isVisible(),
    status: text('[data-test-id="journey-status"]'),
    typeLabel: text('[data-test-id="type"]'),
    typeValue: text('[data-test-id="type-value"]'),
    startDateLabel: text('[data-test-id="start-date"]'),
    startDateValue: text('[data-test-id="start-date-value"]')
  },

  // Journey Owner Widget
  isOwnerWidgetVisible: isVisible('[data-test-id="journey-owner-widget"]'),
  isUserWidgetVisible: isVisible('[data-test-id="user-info-wrapper"]'),
  
  updateButton: {
    text: text(updateButton),
    isDisabled: hasClass('disabled', updateButton),
    click: clickable(updateButton)
  },

  groupSelection: {
    isVisible: isVisible(groupSelection),
    selectFirstOption: async function() {
      await clickTrigger(groupSelection);
      await selectChoose(groupSelection, '.ember-power-select-option', 0);
    },
    selectedValue: text(groupSelectionValue),
    label: text(groupSelectionLabel)
  },

  agentSelection: {
    isVisible: isVisible(agentSelection),
    selectFirstOption: async function() {
      await clickTrigger(agentSelection);
      await selectChoose(agentSelection, '.ember-power-select-option', 0);
    },
    selectedValue: text(agentSelectionValue),
    label: text(agentSelectionLabel)
  },

  clickJourneyProgressTab: clickable('[data-test-id="journey_progress"]'),
  clickJourneyDetailsTab: clickable('[data-test-id="journey_details"]'),

  // Pagination controls
  paginationControls: {
    isRendered: isPresent('[data-test-pagination="pagination-details"]'),
    previousPageRendered: isPresent('.page-nav-btns [data-test-id="pageNavPrev"]'),
    nextPageRendered: isPresent('.page-nav-btns [data-test-id="pageNavNext"]'),
    previousPage: clickable('.page-nav-btns [data-test-id="pageNavPrev"]'),
    nextPage: clickable('.page-nav-btns [data-test-id="pageNavNext"]'),
    previousPageDisabled: attribute('disabled', '.page-nav-btns [data-test-id="pageNavPrev"]'),
    perPagePagination: isPresent('[data-test-id="update-per-page"]'),
    openPerPagePagination: clickable('[data-test-id="update-per-page"]'),
    perPageOptions: {
      isRendered: isPresent('[data-test-id="update-per-page"]'),
      options: collection('[data-test-id="update-per-page"] .per-page-option')
    }
  }
});