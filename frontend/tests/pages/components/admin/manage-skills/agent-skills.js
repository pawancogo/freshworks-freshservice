import { create, collection, text, isVisible, clickable, fillable, hasClass, triggerable, property, attribute } from 'ember-cli-page-object';

export default create({
  // Table header
  headers: collection('.agent-skills-list-table thead th', {
    dataNameAttr: attribute('data-name'),
  }),
  // Table rows
  rows: collection('.agent-skills-list-table tbody tr', {
    skillTitle: text('.agent-skill-cell'),
    proficiency: text('.agent-skills-proficiency-level'),
    isEnabled: property('checked', '[data-name="status"] input'),
    isBeginner: hasClass('ember-badge-warning', '[data-test-id="agent-skill-proficiency-dropdown"] .ember-badge'),
    isIntermediate: hasClass('ember-badge-info', '[data-test-id="agent-skill-proficiency-dropdown"] .ember-badge'),
    isExpert: hasClass('ember-badge-success', '[data-test-id="agent-skill-proficiency-dropdown"] .ember-badge'),
    dissociateButton: {
      scope: '.skill-row-action-delete-btn',
      isDisabled: hasClass('disabled'),
      hover: triggerable('mouseenter', ''),
      click: clickable()
    },
    learnMoreTooltip: {
      scope: '.dissociate-skill-tooltip',
      isVisible: isVisible('', { resetScope: true, scope: '.manage-agent-skills-slider' }),
      i18nTextWithLearnLink: text('', { resetScope: true, scope: '.manage-agent-skills-slider' }) // this should have learnMore link, even though the translation not rendered
    },
    dissociateButtonTooltip: {
      scope: '.ember-tooltip.tooltip',
      isVisible: isVisible('', { resetScope: true, scope: '.manage-agent-skills-slider' }),
      text: text('', { resetScope: true, scope: '.manage-agent-skills-slider' })
    },
    proficiencyCell: {
      readonly: {
        scope: '[data-test-id="agent-skill-proficiency-readonly"]',
        isVisible: isVisible(),
      },
      editable: {
        scope: '[data-test-id="agent-skill-proficiency-dropdown"]',
        isVisible: isVisible(),
        openDropdown: clickable('.ember-basic-dropdown-trigger'),
        options: collection('.ember-basic-dropdown-content li', {
          text: text(),
          click: clickable()
        })
      }
    },
    statusCell: {
      scope: '[data-name="status"]',
      toggleSwitch: {
        scope: 'input',
        click: clickable(),
        isChecked: property('checked'),
        isDisabled: property('disabled'),
      }
    },

    checkboxCell: {
      scope: '.checkbox-cell',
      isChecked: property('checked', 'input'),
      click: clickable('input'),
    },
  }),

  // Empty state
  isEmptyStateVisible: isVisible('.empty-state-container'),

  // Search
  fillSearch: fillable('[data-test-id="agent-skill-search-input"]'),
  triggerKeyUpOnSearchField: triggerable('keyup', '[data-test-id="agent-skill-search-input"]'),
  agentSkillSearchInput: isVisible('[data-test-id="agent-skill-search-input"]'),

  // Filter
  openFilter: clickable('[data-test-id="agent-skill-filter-dropdown"] .ember-basic-dropdown-trigger'),
  filterOptions: collection('.basic-dropdown-item', {
    label: text(),
    click: clickable(),
  }),
  agentSkillFilterDropdown: isVisible('[data-test-id="agent-skill-filter-dropdown"]'),

  pagination: {
    scope: '.agent-skills-list-table-wrapper',
    next: {
      click: clickable('[data-test-id="pageNavNext"]'),
      disabled: hasClass('disabled', '[data-test-id="pageNavNext"]'),
    },
    prev: {
      click: clickable('[data-test-id="pageNavPrev"]'),
      disabled: hasClass('disabled', '[data-test-id="pageNavPrev"]'),
    }
  },

  // Utility
  isTableVisible: isVisible('.agent-skills-list-table'),

  // associate skills button in modal dialog

  associateSkillsButton: {
    scope: '[data-test-id="modal-header-associate-skills-button"]',
    isVisible: isVisible(),
    click: clickable(),
  },

  associateSkillBtnInEmptyState: {
    scope: '[data-test-id="associate-skill-btn-in-empty-state"]',
    isVisible: isVisible(),
    click: clickable(),
  },

  // bulk action button
  bulkEnableButton: {
    scope: '[data-test-id="bulk-skill-enable-btn"]',
    isDisabled: attribute('disabled'),
    isVisible: isVisible(),
    click: clickable()
  },
  bulkDisableButton: {
    scope: '[data-test-id="bulk-skill-disable-btn"]',
    isVisible: isVisible(),
    isDisabled: attribute('disabled'),
    click: clickable()
  },
  bulkDissociateButton: {
    scope: '[data-test-id="bulk-skill-dissociate-btn"]',
    isVisible: isVisible(),
    isDisabled: attribute('disabled'),
    click: clickable()
  },
  // confirm dissociate modal dialog
  confirmDissociateModal: {
    scope: '.manage-agent-skills-confirmation-modal',
    isOpen: isVisible(),
    confirmButtonClick: clickable('[data-test-id="cancel-confirmation-submit"]'),
    cancelButtonClick: clickable('[data-test-id="cancel-confirmation-cancel"]'),
  },
  // confirm skill enable modal dialog
  confirmSkillEnableModal: {
    scope: '.manage-agent-skills-confirmation-modal.skill-enable-confirmation-modal',
    isOpen: isVisible(),
    confirmButtonClick: clickable('[data-test-id="cancel-confirmation-submit"]'),
    cancelButtonClick: clickable('[data-test-id="cancel-confirmation-cancel"]'),
    proficiencyUpdateTypeAuto: {
      scope: '#update-type-proficiency-auto',
      isSelected: property('checked', ''),
      clickRadioOption: clickable(),
    },
    proficiencyUpdateTypeManual: {
      scope: '[data-test-id="skill-proficiency-update-manual-container"]',
      isSelected: property('checked', '#update-type-proficiency-manual'),
      clickRadioOption: clickable('#update-type-proficiency-manual'),
      // dropdown
      openDropdown: clickable('.ember-basic-dropdown-trigger'),
      proficiencyOptions: collection('.ember-basic-dropdown-content li', {
        text: text(),
        click: clickable()
      }),
    }
  }
});
