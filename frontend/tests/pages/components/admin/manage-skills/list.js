import { collection, clickable, fillable, text, isVisible, hasClass, create, triggerable, attribute } from 'ember-cli-page-object';
import { waitFor } from '@ember/test-helpers';

export default create({
	manageSection: {
		scope: '.manage-section.setting-box[3]',
		isVisible: isVisible(),
		clickManageButton: clickable('.btn-link.manage-btn')
	},

	manageSettings: collection('.manage-section .setting-box', {
		isVisible: isVisible(),
		clickManageButton: clickable('.btn-link.manage-btn')
	}),

	manageAgentSlider: {
		scope: '.manage-skills-slider',
		isVisible: isVisible()
	},

	manageAgentSkillSlider: {
		scope: '.manage-agent-skills-slider',
		isVisible: isVisible(),
		backButton: {
			scope: '[data-test-id="modal-header-back-button"]',
			isVisible: isVisible(),
			click: clickable()
		}
	},
	// Table elements
	tableWrapper: {
		scope: '.table-wrapper',
		isVisible: isVisible(),
	},

	table: {
		scope: 'table',
		headers: collection('thead th', {
			text: text()
		}),
		rows: collection('tbody tr', {
			checkbox: {
				scope: '[data-test-id="checkbox-cell"] input[type="checkbox"]',
				isVisible: isVisible(),
				check: clickable()
			},
			name: text('.actor-name'),
			email: text('.actor-email'),
			skillCount: text('.skill-count-cell-btn'),
			skillCountCell: {
				scope: '.skill-count-cell-btn',
				click: clickable()
			}
		})
	},

	emptyState: {
		scope: '.empty-state-msg',
		isVisible: isVisible(),
	},

	// Search functionality
	searchInput: {
		scope: 'input[data-test-id="agent-search"]',
		fillIn: fillable(),
		value: text(),
		isVisible: isVisible()
	},

	triggerKeyUpOnSearchField: triggerable('keyup', '[data-test-id="agent-search"]'),
	groupDropdownTrigger: clickable('[formserv-field-name="agent_group_id"] .ember-power-select-trigger'),
	groupDropdownInput: fillable('[formserv-field-name="agent_group_id"] .ember-power-select-trigger .ember-power-select-trigger-multiple-input'),

	// Filter functionality
	filterButton: {
		scope: '#view-query-form-trigger',
		click: clickable(),
		isVisible: isVisible(),
		hasActiveClass: hasClass('active')
	},

	filterSection: {
		scope: '.manage-settings-filter-form',
		isVisible: isVisible()
	},

	agentGroupFilter: {
		scope: '[data-test-field-name="agent_group_id"]',
		selectOption: fillable('select'),
		isVisible: isVisible()
	},

	departmentFilter: {
		scope: '[data-test-field-name="department_id"]',
		selectOption: fillable('select'),
		isVisible: isVisible()
	},

	locationFilter: {
		scope: '[data-test-field-name="location_id"]',
		selectOption: fillable('select'),
			isVisible: isVisible()
	},

	workScheduleFilter: {
		scope: '[data-test-field-name="work_schedule_id"]',
		isVisible: isVisible(),
		trigger: {
			scope: '.ember-power-select-trigger',
			click: clickable(),
			isVisible: isVisible(),
			placeholder: text('.ember-power-select-placeholder'),
			selectedText: text('.ember-power-select-selected-item')
		},
		dropdown: {
			scope: '.ember-power-select-dropdown',
			isVisible: isVisible(),
			options: collection('.ember-power-select-option', {
				text: text(),
				click: clickable()
			})
		}
	},

	agentTypeFilter: {
		scope: '[data-test-field-name="agent_license_type"].checkbox-group',
		isVisible: isVisible(),
		checkboxes: collection('input[type="checkbox"]', {
			check: clickable(),
			isChecked: hasClass('checked')
		})
	},

	applyFiltersButton: {
		scope: '.form-button--submit',
		click: clickable(),
		isVisible: isVisible()
	},

	discardFiltersButton: {
		scope: '#view-query-form-reset',
		click: clickable(),
		isVisible: isVisible()
	},

	// Pagination
	pagination: {
		scope: '#top-pagination-next',
		click: clickable()
	},

	paginationButtons: collection('.pagination-button', {
		click: clickable(),
		text: text()
	}),

	isSearchVisible() {
		return this.searchInput.isVisible;
	},

	// Actions
	search(query) {
		return this.searchInput.fillIn(query);
	},

	isDataLoading() {
		return this.tableWrapper.isVisible && this.table.rows.length > 0;
	},

	// Bulk selection and association
	bulkSelection: {
		scope: '.bulk-action-wrapper',
		isVisible: isVisible(),
		text: text('.bulk-action-text'),
		associateButton: {
			scope: '.bulk-associate-btn',
			click: clickable(),
			isVisible: isVisible()
		}
	},

	// Bulk association modal
	bulkAssociationModal: {
		scope: '.bulk-associate-skills-confirmation-modal',
		isVisible: isVisible(),

		title: text('.modal-title'),

		// Skill dropdowns
		expertSkillsDropdown: {
			scope: '.skill-dropdown-group:nth-of-type(1) .ember-power-select-trigger',
			click: clickable(),
			search: fillable('.ember-power-select-trigger-multiple-input')
		},

		intermediateSkillsDropdown: {
			scope: '.skill-dropdown-group:nth-of-type(2) .ember-power-select-trigger',
			click: clickable(),
			search: fillable('.ember-power-select-trigger-multiple-input')
		},

		beginnerSkillsDropdown: {
			scope: '.skill-dropdown-group:nth-of-type(3) .ember-power-select-trigger',
			click: clickable(),
			search: fillable('.ember-power-select-trigger-multiple-input')
		},

		dropdownOptions: collection('.ember-power-select-dropdown .ember-power-select-option', {
			text: text('.skill-option'),
			click: clickable()
		}, { resetScope: true }),

		maxLimitAlert: {
			scope: '.max-limit [data-test-id="fs-alert-id"]',
			isVisible: isVisible(),
			text: text()
		},

		submitButton: {
			scope: '[data-test-id="cancel-confirmation-submit"]',
			click: clickable(),
			isVisible: isVisible(),
			isDisabled: attribute('disabled'),
		},

		cancelButton: {
			scope: '[data-test-id="cancel-confirmation-cancel"]',
			click: clickable(),
			isVisible: isVisible()
		}
	},

	// Helper methods for PowerSelect interactions
	async selectWorkSchedule(optionText) {
		// Click to open the dropdown
		await this.workScheduleFilter.trigger.click();

		// Wait for dropdown to appear
		await waitFor('.ember-power-select-dropdown');

		// Find and click the option that contains the text
		const optionsCount = this.workScheduleFilter.dropdown.options.length;
		for (let i = 0; i < optionsCount; i++) {
			const option = this.workScheduleFilter.dropdown.options.objectAt(i);
			const optionText_normalized = await option.text;
			if (optionText_normalized && optionText_normalized.includes(optionText)) {
				await option.click();
				return;
			}
		}

		// If no option found, throw an error
		throw new Error(`Work schedule option "${optionText}" not found in ${optionsCount} options`);
	},

	// Helper methods for bulk association testing
	async selectAgentsAndOpenBulkModal(agentIndices = [0]) {
		for (const index of agentIndices) {
			await this.table.rows[index].checkbox.check();
		}
		await this.bulkSelection.associateButton.click();
		await waitFor('.bulk-associate-skills-confirmation-modal');
	},

	async selectSkillInDropdown(skillType, skillText) {
		const dropdown = this.bulkAssociationModal[`${skillType}SkillsDropdown`];
		await dropdown.click();
		await dropdown.search(skillText);
		await waitFor('.ember-power-select-option');
		await this.bulkAssociationModal.dropdownOptions[0].click();
	},

	// Helper to check if submit button is disabled
	isSubmitButtonDisabled() {
		const submitButton = document.querySelector('[data-test-id="cancel-confirmation-submit"]');
		return submitButton && submitButton.hasAttribute('disabled');
	}
});