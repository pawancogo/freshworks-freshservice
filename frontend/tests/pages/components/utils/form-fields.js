import { create, clickOnText, clickable, collection } from 'ember-cli-page-object';
import { click, find, findAll, triggerEvent, waitFor, fillIn } from '@ember/test-helpers';

import { selectChoose } from 'ember-power-select/test-support';
import { typeInSearch, clickTrigger, findContains } from 'ember-power-select/test-support/helpers';

import { clickTrigger as basicDropdownClickTrigger } from 'ember-basic-dropdown/test-support/helpers';

import moment from 'moment';

/**
 * @param {string} scope - A fully qualified selector
*/
const getScopePrefix = (scope) => (scope ? `${scope} ` : '');

export default create({
	scrollInfinityLoaderInView: () => find('.load-spinner').scrollIntoView(),

	async addDropboxAttachment() {
		let isDropdown = document.querySelector('.attach-files-btn');
		// open
		if(isDropdown) await basicDropdownClickTrigger('.attach-files-btn');
		await click('[data-test-id="dropbox-integration"]');
		// close
		if(isDropdown) await basicDropdownClickTrigger('.attach-files-btn');
	},

	async addAttachment(fileName) {
		let isDropdown = document.querySelector('.attach-files-btn');
		// open
		if(isDropdown) await basicDropdownClickTrigger('.attach-files-btn');
		await triggerEvent('input#attach_file', 'change', { files: [new File([`${fileName}`], `${fileName}.txt`, { type: 'text/plain' })] });
		// close
		if(isDropdown) await basicDropdownClickTrigger('.attach-files-btn');
	},

	async dropAttachments(fileName) {
		await triggerEvent('[data-test-id="attachment-list-container-drag-drop"]', 'drop', {
			dataTransfer: {
				files: [new File([fileName], fileName)]
			}
		});
	},

	removeAttachment: collection('[data-test-id="attached-file"]', {
		deleteFile: clickable('.delete-file')
	}),

	clickDropdownOption: clickOnText('.ember-basic-dropdown-content'),

	// Click on the option matching the text inside the dropdown list items.
	// Use this to avoid text collisions when .ember-basic-dropdown-content may have the matching text.
	clickDropdownOptionLi: clickOnText('.ember-basic-dropdown-content li'),

	async clickOnExactDropdownOption(exactText) {
		const allOptions = Array.from(document.querySelectorAll('.ember-basic-dropdown-content li, .ember-power-select-option, [data-option-index]'));
		const exactOption = allOptions.find(el => el.textContent?.trim() === exactText);
		
		if (exactOption) {
			await click(exactOption);
		} else {
			throw new Error(`Could not find option with exact text: "${exactText}"`);
		}
	},

	async clickCheckbox(fieldName, optionText) {
		let input = this.getCheckBoxDOM(fieldName, optionText);
		if(input) {
			await click(input);
			return input;
		}
	},

  getCheckBoxDOM(fieldName, optionText) {
		let labelIndex;
		let fieldSelector = `[data-test-field-name="${fieldName}"]`;

		if (!optionText) {
			return document.querySelector(`${fieldSelector} input`);
		}

		let options = document.querySelectorAll(`${fieldSelector} .checkbox-field label`);
		options.forEach(function(option, index) {
			let text = option && option.innerText.trim() || '';
			if(text.includes(optionText)) {
				labelIndex = index;
			}
		});

		return options[labelIndex]?.previousElementSibling;
  },

	isCheckBoxChecked(field, optionText) {
		if(typeof field === 'string') {
			return this.getCheckBoxDOM(field, optionText)?.checked;
		}

		return field?.checked;
	},

	findDOMByText(text, rootTree){
		if(!rootTree) throw 'Should mention root DOM';

		const treeWalker = document.createTreeWalker(rootTree, NodeFilter.SHOW_TEXT);

		while (treeWalker.nextNode()) {
			const node = treeWalker.currentNode;
			if (node.nodeType === Node.TEXT_NODE && node.textContent === text) return node.parentNode;
		}
	},

	/**
	 * @param {string} testId - data test id of the field
	 * @param {string} optionText - option text to select
	 * @param {boolean} strictCheck - if dropdown content has same text, we can use this option
	 * @param {string} rootElement - if trigger and dropdown content has same text we can specify rootElement
	 */
	async selectBasicDropdown(testId, optionText, strictCheck = false, rootElement = '') {
		let field = `[data-test-id=${testId}]`;

		await basicDropdownClickTrigger(field);

		if(strictCheck) {
			field = find(field);
			field = rootElement ? field.querySelector(rootElement) : field;
			click(this.findDOMByText(optionText, field));
		} else {
			// if multiple options are present select the last item in array, then use strictCheck
			optionText && await this.clickDropdownOption(optionText);
		}
	},

	/**
	 * Selects the given option in a basic dropdown selected via the given class name
	 *
	 * @public
	 * @param {string} className - class name of the dropdown
	 * @param {string} optionText - option text to select
	 */
	async selectBasicDropdownByClassName(className, optionText) {
		let fieldSelector = `.${className}`;

		await basicDropdownClickTrigger(fieldSelector);
		await this.clickDropdownOption(optionText);
	},

	/**
	 * Returns the selected option text in a basic dropdown selected via the given test id
	 *
	 * @public
	 * @param {string} testId - data test id of the field
	 */
	getBasicDropdownSelectedText(testId) {
		let fieldSelector = `[data-test-id="${testId}"] .ember-basic-dropdown-trigger`;

		return find(fieldSelector).innerText.trim();
	},

	/**
	 * Returns the selected option text in a power select 'PS' dropdown selected via the given test field name
	 *
	 * @public
	 * @param {string} fieldName - data test field name of the field
	 */
	 getPSDropdownSelectedTextByName(fieldName, options = {}) {
		let fieldSelector = `[data-test-field-name="${fieldName}"] .ember-power-select-selected-item`;

		if(options?.scope) return find(`${fieldSelector} ${options.scope}`).innerText.trim();
		return find(fieldSelector)?.innerText?.trim();
	},


	/**
	 * Returns the selected option text in a power select 'PS' dropdown selected via the given test field name
	 *
	 * @public
	 * @param {string} fieldName - data test field name of the field
	 */
	 getPSMultiSelectTextsByName(fieldName) {
		let fieldSelector = `[data-test-field-name="${fieldName}"] .ember-power-select-multiple-option`;
		return [...findAll(fieldSelector)].map(selected => selected.innerText.trim()).join(',');
	},

	getFieldConflictMessage(fieldName, isNested = false) {
		let fieldSelector = isNested
		? `[data-test-field-name="${fieldName}"] ~ .conflict-banner`
		: `[data-test-field-name="${fieldName}"] .conflict-banner`;

		return find(fieldSelector)?.innerText ?? '';
	},

	async applyFieldIncomingChange(fieldName, isNested = false) {
		let fieldApplySelector = isNested
		? `[data-test-field-name="${fieldName}"] ~ .conflict-banner button`
		: `[data-test-field-name="${fieldName}"] .conflict-banner button`;

		await click(fieldApplySelector);
	},

	/**
	 * Selects the given single option in a power select via given test id
	 *
	 * @public
	 * @param {string} fieldName - name of the field
	 * @param {string} optionToSelect - value of the option
	 * @param {string} scope - Optional: A fully qualified selector. It should be provided when fieldName is not unique in page.
	 */
	async selectSingle(fieldName, optionToSelect, scope) {
		let fieldSelector = `${getScopePrefix(scope)}[data-test-field-name="${fieldName}"]`;

		await clickTrigger(fieldSelector);
		await selectChoose(fieldSelector, '.ember-power-select-option', optionToSelect);
	},

	/**
	 * Selects the given single option in a power select via given text
	 *
	 * @public
	 * @param {string} fieldName - name of the field
	 * @param {string} text - select option based on text, it is difficult when there are 100's of options
	 * @param {string} scope - Optional: A fully qualified selector. It should be provided when fieldName is not unique in page.
	 */
	async selectSingleByText(fieldName, optionText, scope) {
		let selectIndex = -1;
		let fieldSelector = `${getScopePrefix(scope)}[data-test-field-name="${fieldName}"]`;

		await clickTrigger(fieldSelector);

		let options = document.querySelectorAll(`${fieldSelector} .ember-power-select-option`);
		options.forEach((option, index) => {
			let text = option && option.innerText.trim() || '';
			if(text.includes(optionText)) selectIndex = index;
		});

		await selectChoose(fieldSelector, '.ember-power-select-option', selectIndex);
	},

	async selectSingleByClassName(className, optionToSelect, scope) {
		const selector = `${getScopePrefix(scope)}${className}`
		await clickTrigger(selector);
		await selectChoose(selector, '.ember-power-select-option', optionToSelect);
	},

	/**
	 * @public
	 * @param {string} fieldName - name of the field
	 * @param {string} optionText - will be used to check if this exists in the dropdown
	 * @param {string} searchTerm - optional string ( in case of autocomplete dropdown fields)
	 * @param {string} scope - optional parent selector, can be used when fieldName is not unique in page
	 * @returns The option(li) element
	*/
	async checkIfOptionExists(fieldName, optionText, searchTerm, scope) {
		let fieldSelector = `${getScopePrefix(scope)}[data-test-field-name="${fieldName}"]`;
		let fieldDropdownEle = `${fieldSelector} .ember-basic-dropdown .ember-basic-dropdown-content-wormhole-origin`;
		if(!document.querySelector(fieldDropdownEle)) {//if dropdown is already opened
			await clickTrigger(fieldSelector);
		}

		if(searchTerm) {
			await typeInSearch(fieldSelector, searchTerm);
		}

		let optionsSelector = `${fieldDropdownEle} ul li`;
		return findContains(optionsSelector, optionText);
	},

	/**
	 * @public
	 * @param {string} fieldName - name of the field
	 * @param {boolean} getOptions - will query the field options if passed as true
	 * @returns {object} { label, selected, options, count }
	 */
	async getDataForField(fieldName, getOptions = false, scope, getFieldProperties=false) {
		const selector = `${getScopePrefix(scope)}[data-test-field-name="${fieldName}"]`
		let field = find(selector);
		let label = field.querySelector('label') || '';
		let options = [];
		let selected = null;
		let tooltip = '';
		const properties = { hidden: field.hidden };

		if (label) {
			label = label.cloneNode(true);
			// when label has star (required field)
			if (typeof label.children[0] !== 'undefined') {
				label.removeChild(label.children[0]);
			}

			label = label.textContent.trim();
		}

		if (getOptions) {
			if (field.classList.contains('autocomplete-field')) {
				// autocomplete field options are not prepopulated, they are fetched on demand
				// get selected
				if (field.querySelectorAll('.ember-power-select-multiple-option').length) {

					selected = [];
					let options = field.querySelectorAll('.ember-power-select-multiple-option');
					options.forEach((option) => {
						option = option.cloneNode(true);
						// remove the close button
						option.removeChild(option.children[0]);
						selected.push(option.innerText.trim());
					});

				} else {
					// get selected
					if (field.querySelector('.ember-power-select-selected-item')) {
						selected = field.querySelector('.ember-power-select-selected-item').innerText?.trim();
					}
				}

			} else if (field.classList.contains('select-field') || field.classList.contains('dependent-select-dropdown-field')) {
				// get selected
				if (field.querySelector('.ember-power-select-selected-item')) {
					selected = field.querySelector('.ember-power-select-selected-item').innerText?.trim();
				}

				// click
				await clickTrigger(selector);

				// get options
				options = await findAll(`${selector} .ember-power-select-option`);
				options = options.map((option) => option.innerText);

				properties['editable'] = !field.querySelector('.ember-power-select-trigger').ariaDisabled;
				properties['required'] = field.querySelectorAll('label .star').length !== 0

			} else if (field.classList.contains('radio-group')) {
				options = field.querySelectorAll('[type=radio]');
				selected = {
					value: field.querySelector('input:checked').value,
					checked: field.querySelector('input:checked').checked
				};
			}
		}

		if (getFieldProperties) {
			if (field.classList.contains('checkbox-field') || field.classList.contains('text-field')) {
				properties['editable'] = !field.querySelector('input').disabled;
			} else if (field.classList.contains('textarea-field')) {
				properties['editable'] = !field.querySelector('textarea').disabled;
			}
			properties['required'] = field.querySelectorAll('label .star').length !== 0;
			const tooltipTarget = field.querySelector(' .ember-power-select-trigger') || field.querySelector(' input') || field.querySelector(' textarea');
			if (tooltipTarget && !tooltipTarget.disabled) {
				await triggerEvent(tooltipTarget, 'mouseenter');
				await new Promise(resolve => setTimeout(resolve, 100));
				const tippyTooltip = document.querySelector('[data-tippy-root] .tippy-content');
				if (tippyTooltip) {
					tooltip = tippyTooltip.innerText ?? '';
				}
			}
		}

		// Date fields
		if (field.classList.contains('date-field')) {

			selected = field.querySelector('input[type="text"].date-text-field').value?.trim();

		} else if (field.classList.contains('date-time-split-field')) {
			const dateValue = field.querySelector('input[type="text"].date-text-field').value?.trim();
			const timeValue = field.querySelector('.time-picker-wrapper .ember-power-select-selected-item')?.innerText?.trim();

			selected = [dateValue, timeValue];
		}

		// Close the dropdown that is opened earlier on the way out !
		if (field.classList.contains('select-field') || field.classList.contains('dependent-select-dropdown-field')) {
			await clickTrigger(selector);
		}

		return {
			label,
			tooltip,
			selected,
			options,
			count: options.length,
			properties
		};
	},

	/**
	 * Select the given option with given search term in a
	 * autocomplete field selected via test field name
	 *
	 * @public
	 * @param {string} fieldName - name of the field
	 * @param {string} searchTerm - search term to be typed
	 * @param {string} optionToSelect - value of the option
	 * @param {string} scope - Optional: A fully qualified selector.
	 */
	async autocompleteSelectMultiple(fieldName, searchTerm, optionToSelect, scope) {
    let fieldSelector = `${getScopePrefix(scope)}[data-test-field-name="${fieldName}"]`;

		await clickTrigger(fieldSelector);
		await typeInSearch(fieldSelector, searchTerm);
		await selectChoose(fieldSelector, '.ember-power-select-option', optionToSelect);
	},

	/**
	 * Selects the searched text in a power select via given search query
	 *
	 * @public
	 * @param {string} fieldName - name of the field
	 * @param {string} searchTerm - search term to be typed
	 * @param {string} optionToSelect - text value of the option
	 * @param {string} scope - Optional: A fully qualified selector.
	 */
	async autocompleteSelectMultipleByText(fieldName, searchTerm, optionText, scope) {
		let selectIndex = -1;
		let fieldSelector = `${getScopePrefix(scope)}[data-test-field-name="${fieldName}"]`;

		await clickTrigger(fieldSelector);
		await typeInSearch(fieldSelector, searchTerm);

		let opitons = document.querySelectorAll(`${fieldSelector} .ember-power-select-option`);
		opitons.forEach(function(option, index) {
			let text = option && option.innerText.trim() || '';
			if(text.includes(optionText)) selectIndex = index;
		});

		await selectChoose(fieldSelector, '.ember-power-select-option', selectIndex);
	},

	// We are not able to set attribute @dataTestId in core ember-power-select component.
	// So use this as an alternative of autocompleteSelectMultiple.
	async autocompleteSelectMultipleByClassName(className, searchTerm, optionToSelect) {
		let fieldSelector = `.${className}`;

		await clickTrigger(fieldSelector);
		await typeInSearch(fieldSelector, searchTerm);
		await selectChoose(fieldSelector, '.ember-power-select-option', optionToSelect);
	},

	async autocompleteSelectMultipleWithoutSearch(fieldName, optionToSelect) {
		let fieldSelector = `[data-test-field-name="${fieldName}"]`;

		await clickTrigger(fieldSelector);
		await selectChoose(fieldSelector, '.ember-power-select-option', optionToSelect);
	},

	/**
	 * Selects the given date in a date field selected via test field name
	 *
	 * @public
	 * @param {string} fieldName - name of the field
	 * @param {string} date - formattedDate (YYYY-MM-DD)
	 * @param {string} scope - Optional: A fully qualified selector. It should be provided when fieldName is not unique in the page.
	 */
	async calendarSelectSingleDate(fieldName, date, scope) {
		await basicDropdownClickTrigger(`${getScopePrefix(scope)}[data-test-field-name="${fieldName}"]`);

		await this.selectDateInCalendar(fieldName, date);
	},

	/**
	 * Can select date from different month and year in a calendar via test field name
	 *
	 * @public
	 * @param {string} fieldName - name of the field - data-test-field-name
	 * @param {number, string} - month to be chosen [ 00 -> Jan ,.., 11 -> Dec ](moment std) //todo : supports only en for now.
	 * @param {number, string} - year to be chosen
	 * @param {string} fullDate - formattedDate (YYYY-MM-DD)
	 *
	 * Asking for month & year via arguments and not using the 'date' value to
	 * figure them out because of having different date format possibilities.
	 */
	 async calendarSelectAnySingleDate(fieldName, mon, year, fullDate) {
		await basicDropdownClickTrigger(`[data-test-field-name="${fieldName}"]`);

		const month = moment().month(mon).format("MMM");

		await this.selectBasicDropdownByClassName("calendar-dropdown-year #year-dropdown", year); //open the given year
		await this.selectBasicDropdownByClassName("calendar-dropdown-month #month-dropdown", month); //open the given month

		await this.selectDateInCalendar(fieldName, fullDate);
	},

	/**
	 * Selects a date range in a calendar based on the specified field name and scope.
	 *
	 * @async
	 * @function selectCalendarRange
	 * @param {string} fieldName - The name of the field in the calendar that you want to select.
	 * @param {Object} range - An object containing the date range to be selected.
	 * @param {string} range.fromDate - The start date in the format 'YYYY-MM-DD'.
	 * @param {string} range.toDate - The end date in the format 'YYYY-MM-DD'.
	 * @param {string} scope - The scope or context in which the calendar is located.
	 * @returns {Promise<void>} A promise that resolves when the date range selection is complete.
	 * 
	 * @example
	 * Usage example:
	 * await selectCalendarRange('datefieldName', { fromDate: '2023-01-01', toDate: '2023-01-10' }, 'formScope');
	 */
	async selectCalendarRange(fieldName, range, scope) {
		const { fromDate, toDate } = range;

		// Trigger the dropdown for date selection
		await basicDropdownClickTrigger(`${getScopePrefix(scope)}[data-test-field-name="${fieldName}"]`);

		// Get month and year details from dates
		const fromDateDetails = this._getMonthAndYearFromDate(moment(fromDate));
		const toDateDetails = this._getMonthAndYearFromDate(moment(toDate));

		// Select the year and month for the fromDate
		await this.selectYearAndMonth(fromDateDetails, 'left');
		await this.selectDateInCalendar(fieldName, fromDate);

		// Select the year and month for the toDate
		await this.selectYearAndMonth(toDateDetails, 'right');
		await this.selectDateInCalendar(fieldName, toDate);
	},

	/**
	* Selects the year and month in the calendar dropdown.
	*
	* @async
	* @function selectYearAndMonth
	* @param {Object} dateDetails - The details of the date[ Date Obj ].
	* @param {string} dateDetails.year - The year to select.
	* @param {string} dateDetails.month - The month to select.
	* @param {string} [side] - Optional. The side of the calendar ('left' or 'right'). Defaults to no side(if only one date picker is used instead of data-range).
	* @returns {Promise<void>} A promise that resolves when the selection is complete.
	*/
	async selectYearAndMonth({ year, month }, side) {
		// Determine the dropdown selectors
		const yearDropdown = side ? `${side}-year-dropdown` : 'year-dropdown';
		const monthDropdown = side ? `${side}-month-dropdown` : 'month-dropdown';

		// Select the year and month
		//TODO:ITOM:AMS - check if there is any other way to select month based on the index instead of month shortform
		await this.selectCalendarDropdownByClassName(`calendar-dropdown-year #${yearDropdown}`, year);
		await this.selectCalendarDropdownByClassName(`calendar-dropdown-month #${monthDropdown}`, month);
	},

	_getMonthAndYearFromDate(date){
		return {
			month : date.format('MMM'),
			year	:	date.format('YYYY')
		}
	},

	/**
	 * Selects the given optionText in a calendar dropdown (year/month) via the given class name.
	 * Uses clickDropdownOptionLi to scope search to li elements only, avoiding text collision
	 *
	 * @public
	 * @param {string} className - class name of the dropdown
	 * @param {string} optionText - text matching any of the options inside the dropdown list items.
	 */
	async selectCalendarDropdownByClassName(className, optionText) {
		let fieldSelector = `.${className}`;
		await basicDropdownClickTrigger(fieldSelector);
		await this.clickDropdownOptionLi(optionText);
	},

	async selectDateInCalendar(fieldName, date) {
		const fieldSelector = `[data-test-field-name="${fieldName}"] [data-date="${date}"]`;
		await click(fieldSelector);

		// for new UTC pickers
		// Remove cancel/update for all pickers
		// let newUTCPikcer = document.querySelector(fieldSelector)?.closest('.date-picker-wrapper-utc');
		// if(newUTCPikcer) {
		// 	await click(newUTCPikcer.querySelector('.btn-primary'));
		// }
	},

	async openPlanningFieldAndFillValue({ fieldName, name, value, custom, store, moduleName }) {
		const selector = `[data-test-field-name="${fieldName}"]`;

		await click(`${selector} .planning-field-empty`);
		await waitFor(`${selector} .froala-editor-container`, { timeout: 500 });

		if(custom) {
			let model = await store.peekAll(`${moduleName}-planning-field`).findBy('name', name);
			model.description = value;
		} else {
			await fillIn(`${selector} .froala-editor-container .fr-element`, value);
		}

		await click(`${selector} [data-test-id="planning-editor-save-btn"]`);
	},
	/**
	 * Gets the value of a text box field.
	 *
	 * @public
	 * @param {string} fieldName - The data-test-field-name of the field.
	 * @param {string} [scope] - Optional scope selector.
	 * @returns {string|null} The value of the text box, or null if not found.
	 */
	getTextBoxValue(fieldName) {
		const selector = `[data-test-field-name="${fieldName}"]`;
		const field = find(selector);

		if (!field) return null;

		const input = field.querySelector('input[type="text"]');
		return input ? input.value : null;
	},
});
