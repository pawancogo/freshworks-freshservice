import Component from '@glimmer/component';

import { run } from '@ember/runloop';
import { isBlank } from '@ember/utils';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { task, timeout } from 'ember-concurrency';
import { inject as service } from '@ember/service';

import AllyUtils from 'freshservice/utils/ally-utils';
import keyStrokes from 'freshservice/constants/keyboard-code-enums';

const DEBOUNCE_TIMEOUT = 400;

export default class UiComponentsCommonModuleSearchEntitiesComponent extends Component {
	colsCount = this.args.gridColumns;

	@service intl;
	@service fetch;
	@service store;
	@service currentAccount;
	@service flashMessages;

	@tracked results = [];
	@tracked searchTerm = '';
	@tracked showDropdown = false;

	@tracked rowsCount = 0;
	@tracked gridFocused = false;
	@tracked activeColIndex = 0;
	@tracked activeRowIndex = -1;

	resetResults() {
		this.results = [];
		this.searchTerm = '';
		this.showDropdown = false;

		this.rowsCount = 0;
		this.gridFocused = false;
		this.activeColIndex = 0;
		this.activeRowIndex = -1;
	}

	constructor() {
		super(...arguments);
		if(this.args.entityConfig?.searchTerm) {
			this.searchTerm = this.args.entityConfig?.searchTerm;
			this.search.perform();
		}
	}

	markAsActiveCell(activeRowIndex, activeColIndex) {
		this.setAriaActivedescendant(`entity-item-${activeRowIndex}-${activeColIndex}`);
		this.focusToCell(activeRowIndex, activeColIndex);
		document.querySelector(`#entity-row-${activeRowIndex}`).scrollIntoView();
	}

	removeFocusFromCell(rowIndex, colIndex) {
		let cell = this.getItemAt(rowIndex, colIndex);
		cell && cell.classList.remove('dummy-focus');
	}

	focusToCell(rowIndex, colIndex) {
		let cell = this.getItemAt(rowIndex, colIndex);
		cell && cell.classList.add('dummy-focus');
	}

	getItemAt(rowIndex, colIndex) {
		return document.getElementById(`entity-item-${rowIndex}-${colIndex}`);
	}

	getRowIndex(key) {
		let activeRowIndex = this.activeRowIndex;

		switch (key) {
			case keyStrokes.UP_ARROW:
			case keyStrokes.LEFT_ARROW:
				if (activeRowIndex <= 0) {
					activeRowIndex = this.rowsCount - 1;
				} else {
					activeRowIndex--;
				}
				break;
			case keyStrokes.DOWN_ARROW:
			case keyStrokes.RIGHT_ARROW:
				if (activeRowIndex === -1 || activeRowIndex >= this.rowsCount - 1) {
					activeRowIndex = 0;
				} else {
					activeRowIndex++;
				}
		}

		return activeRowIndex;
	}

	setAriaActivedescendant(activeDescendant) {
		let input = document.querySelector('.entity-search-input');
		input && input.setAttribute('aria-activedescendant', activeDescendant);
	}

	@action
	handleComboBoxKeyUp(e) {
		let key = e.which || e.keyCode;

		if(keyStrokes.isVoiceOverCombo(e) || keyStrokes.IGNORE_LIST.includes(key)) {
			e.preventDefault();
			return;
		} else if(keyStrokes.ESCAPE === key) {
			// perform close op if dropdown open
			if(this.gridFocused) {
				this.removeFocusFromCell(this.activeRowIndex, this.activeColIndex);
			}

			this.setAriaActivedescendant(null);
			this.resetResults();

			e.preventDefault();
			return;
		}
	}

	@action
	handleComboBoxInputChange(e) {
		this.searchTerm = e.target.value;
		this.search.perform(e);
	}

	@action
	handleComboBoxKeyDown(e) {
		let activeItem;
		let key = e.which || e.keyCode;
		let activeRowIndex = this.activeRowIndex;
		let activeColIndex = this.activeColIndex;

		if(keyStrokes.isVoiceOverCombo(e) || keyStrokes.MODIFIER_KEYS.includes(key)) {
			e.preventDefault();
			return;
		} else if(e.shiftKey && keyStrokes.TAB === key) {
			this.resetResults();
		} else if (this.rowsCount < 1) return;

		// grid navigation
		switch (key) {
			case keyStrokes.UP_ARROW:
			case keyStrokes.DOWN_ARROW:
				this.gridFocused = true;
				activeRowIndex = this.getRowIndex(key);
				e.preventDefault();
				break;
			case keyStrokes.LEFT_ARROW:
				if (activeColIndex <= 0) {
					activeColIndex = this.colsCount - 1;
					activeRowIndex = this.getRowIndex(key);
				} else {
					activeColIndex--;
				}
				break;
			case keyStrokes.RIGHT_ARROW:
				if (activeColIndex === -1 || activeColIndex >= this.colsCount - 1) {
					activeColIndex = 0;
					activeRowIndex = this.getRowIndex(key);
				} else {
					activeColIndex++;
				}
				break;
			case keyStrokes.ENTER:
				activeItem = this.getItemAt(activeRowIndex, activeColIndex);
				if(activeItem && !activeItem.classList.contains('disabled')) {
					activeItem.click();
					run.next(() => {
						AllyUtils.focusToElement('.entity-search-input')
						this.markAsActiveCell(activeRowIndex, activeColIndex);
					});
				}
				return;
			default:
				return;
		}

		// previous active item
		if (this.getItemAt(activeRowIndex, 0)) {
			this.removeFocusFromCell(this.activeRowIndex, this.activeColIndex);
		}

		// current active item
		activeItem = this.getItemAt(activeRowIndex, activeColIndex);

		// update active states
		this.activeRowIndex = activeRowIndex;
		this.activeColIndex = activeColIndex;

		// handle current active
		if (activeItem) {
			this.markAsActiveCell(activeRowIndex, activeColIndex);
		} else {
			this.setAriaActivedescendant(null);
		}
	}

	@action
	handleDropdown(triggeredFrom, e) {
		let key = e?.which || e?.keyCode;
		let eventType = e.type;

		if(triggeredFrom === 'input' && eventType === 'focus') {
			this.showDropdown = true;
		} else if(triggeredFrom === 'input' && eventType === 'blur' && !this.results.length) {
			this.resetResults();
		} else if(triggeredFrom === 'clear') {

			if(eventType === 'click' || (eventType === 'keydown' && (keyStrokes.TAB === key || keyStrokes.ENTER === key) && !e.shiftKey)) {
				e.preventDefault();
				e.stopPropagation();
				this.resetResults();
			}

			if(eventType === 'click') {
				AllyUtils.focusToElement('.entity-search-input');
			}

		} else if(this.showDropdown && e.target && triggeredFrom === 'modifier') {
			this.args?.closeDropdown?.(e, this.resetResults.bind(this), this.showDropdown);
		}
	}

	@(task(function* () {
		if(!isBlank(this.searchTerm)) {
			yield timeout(DEBOUNCE_TIMEOUT);

			let URL = `${this.args.entityConfig.url}?term=${encodeURIComponent(this.searchTerm)}`;

			if(this.args.workspaceId && this.args.config?.module === 'ticket') {
				URL += `&workspace_ids=${this.args.workspaceId}`;
			}

			const res = yield this.fetch.request(URL, {}).catch(() => {
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
				return [];
			});

			if(res && res.results){
				if(this.currentAccount.isMultiWorkspaceMode){
					res.results.forEach(obj => {
						if(obj.workspace_id){
							obj['workspace'] = this.store.peekRecord('workspace', obj.workspace_id);
						}
					});
				}
	
				this.showDropdown = true;
				this.results = res.results;
	
				this.gridFocused = true;
				this.rowsCount = this.results.length;
			}

		} else if(isBlank(this.searchTerm)) {
			this.results = [];
		}

	}).restartable())
	search;
}
