import Component from '@glimmer/component';

import { A } from '@ember/array';
import { action } from '@ember/object';
import { reads } from 'macro-decorators';
import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import { keyResponder } from 'ember-keyboard';
import { run, debounce } from '@ember/runloop';
import { isEmpty} from '@ember/utils';
import { inject as service } from '@ember/service';
import { underscore } from '@ember/string';
import { storageFor } from 'ember-local-storage';

import { COLUMN_CUSTOMIZER, COLUMN_CUSTOMIZER_EVENTS } from 'freshservice/constants/module-view';

import { updateHeaderModel } from 'freshservice/utils/ember-table-utils';

import AllyUtils from 'freshservice/utils/ally-utils';

@keyResponder
export default class UiComponentsEmberTableWrapperColumnCustomizerComponent extends Component {
	selectedHeaderChildren = '.freeze-column, .frozen-column, .remove-column, .drag-handle, .focus-selected-header-indicator-top, .focus-selected-header-indicator-bottom';

	config = this.args.config;
	headers = this.args.headers;
	dropdown = this.args.dropdown;

	tableTypes = COLUMN_CUSTOMIZER.TABLE_VIEW_TYPES;
	defaultView = COLUMN_CUSTOMIZER.TABLE_VIEW_TYPES.table;
	maxSelection = this.args.maxColSelection || COLUMN_CUSTOMIZER.TABLE_MAX_ALLOWED_HEADERS;

	module = this.config.module;
	skipHeaders = this.config.columnCustomizer.skipHeaders;

	nestedChildHeaders = {};
	allyConfig = {
		ACTIVATE: ({ a11yItemName, index, maxLength }) => {
			return this.intl.t('fs.common.column_customizer.ally_labels.drag_activate', {
				name: a11yItemName,
				index: index + 1,
				maxLength
			});
		},
		MOVE: ({ a11yItemName, index, maxLength, delta }) => {
			return this.intl.t('fs.common.column_customizer.ally_labels.drag_move', {
				name: a11yItemName,
				index: index + 1 + delta,
				maxLength
			});
		},
		CONFIRM: ({ a11yItemName, index, maxLength, delta }) => {
			return this.intl.t('fs.common.column_customizer.ally_labels.drag_confirm', {
				name: a11yItemName,
				index: index + 1 + delta,
				maxLength
			});
		},
		CANCEL: () => {
			return this.intl.t('fs.common.column_customizer.ally_labels.drag_cancel');
		}
	};

	@service intl;
	@service fetch;
	@service store;
	@service currentAccount;
	@service currentUser;
	@service flashMessages;
	@service columnCustomizer;
	@service requestHeader;

	@storageFor('module-view/table-customization') moduleViewTableCutomization;
	@storageFor('module-view/view-preference') moduleViewViewPreference;

	// headers
	@tracked orderedHeaders;
	@tracked selectedHeaders;

	// search
	@tracked searchTerm = '';
	@tracked hasResults = false;
	@tracked columnsCustomized = false;
	@tracked viewPrefCustomized = false;

	@tracked orderedCount = 0;
	@tracked selectedCount = 0;

	@reads('currentUser.isRtl') isRtl;

	// table view preference consumed from current user
	@tracked viewPreference = this.currentUser.getPreferredTableView(underscore(this.config.module)) || this.defaultView;

	get isTaskRunning() {
		return this.saveTableViewPreference.isRunning || this.saveTableColumnsPreference.isRunning;
	}

	get isDataModified() {
		return this.columnsCustomized || this.viewPrefCustomized;
	}

	constructor() {
		super(...arguments);
		this.setSelectedCount();

		// Reasons for maintaining two arrays (orderedHeaders & selectedHeaders) is easy state management

		// Creating fragment for parent and nested headers dynamically during selection/removal
		// and setting its state during the run time seems worse than just changing
		// the values to true/false based on selection/removal/frozen/unfrozen
		// seemed far more better option
		this.orderedHeaders = this.genHeadersModel();
		this.selectedHeaders = this.genHeadersModel();

		this.columnCustomizer.on(COLUMN_CUSTOMIZER_EVENTS.REFRESH_DATA, this.onHeadersUpdate);
		this.columnCustomizer.on(COLUMN_CUSTOMIZER_EVENTS.CLOSE, this.closeColumnCustomizerDropdown);

		// move frozen and sorted to the front of array in orderedHeaders
		this.moveFrozenHeadersToTop();
	}

	setSelectedCount() {
		let selectedHeaders = this.headers.filter(header => {
			let nestedHeaderSelected = false;

			if(header.nested) {
				header.nested.forEach(nestedHeader => {
					if(nestedHeader.selected) {
						nestedHeaderSelected = true;
					}
				});
			}

			if(header.selected ||nestedHeaderSelected) return header;
		});

		selectedHeaders.forEach(header => {
			if(header.nested) {
				header.nested.forEach(nested => {
					if(nested.selected) {
						this.selectedCount++;
						this.orderedCount++;
					}
				});
			}

			if(!(header.name in this.skipHeaders) && header.selected) {
				this.selectedCount++;
				this.orderedCount++;
			}
		});
	}

	genHeadersModel() {
		const headerModels = A([]);

		this.headers.forEach(header => {
			let nestedModels = A([]);

			if(header.nested) {
				header.nested.forEach(nestedHeader => {
					nestedModels.pushObject(
						this.store.createFragment('fragments/generic/table-header', nestedHeader)
					);

					// track child nested headers for a parent in a object
					this.nestedChildHeaders[nestedHeader.name] = header.name;
				});
			}

			// do not push models which are present in skipHeaders
			if(!(header.name in this.skipHeaders)) {
				headerModels.pushObject(
					this.store.createFragment('fragments/generic/table-header', {
						...header.toJSON(),
						nested_headers: nestedModels
					})
				);
			}

		});

		return headerModels;
	}

	addHeaderToList({ name }) {
		let headerName = name;
		let nestedHeaderSelected = false;

		// check if selected header is a nested header
		if(name in this.nestedChildHeaders) {
			nestedHeaderSelected = true;
			headerName = this.nestedChildHeaders[name];
		}

		let orderedHeader = this.orderedHeaders.findBy('name', headerName);
		let selectedHeader = this.selectedHeaders.findBy('name', headerName);

		this.moveSelectedHeaderToEnd(orderedHeader);

		// START
		// handle header for this.selectedHeaders models
		// selected header was a nested header
		if(nestedHeaderSelected) {
			selectedHeader.nested_headers.forEach(nestedHeader => {
				if(nestedHeader.name === name && this.selectedCount < this.maxSelection) {
					nestedHeader.selected = true;
					this.selectedCount++;
				}
			});
		} else {

			// parent header with nested headers was selected
			if(selectedHeader.nested_headers.length) {

				// for parent header
				if(this.selectedCount < this.maxSelection) {
					selectedHeader.selected = true;
					this.selectedCount++;
				}

				// for each nested header under parent header
				selectedHeader.nested_headers.forEach(nestedHeader => {
					if(!nestedHeader.selected && this.selectedCount < this.maxSelection) {
						nestedHeader.selected = true;
						this.selectedCount++;
					}
				});

			}
			// parent header without nested headers
			else if(this.selectedCount < this.maxSelection){
				selectedHeader.selected = true;
				this.selectedCount++;
			}
		}
		// handle header for this.selectedHeaders models
		// END

		// START
		// handle header for this.orderedHeaders models
		// selected header was a nested header
		if(nestedHeaderSelected) {
			orderedHeader.nested_headers.forEach(nestedHeader => {
				if(nestedHeader.name === name && this.orderedCount < this.maxSelection) {
					nestedHeader.selected = true;
					this.orderedCount++;

					// set frozen state of nested header based on parent header frozen state
					if(orderedHeader.selected && orderedHeader.frozen) {
						nestedHeader.frozen = true;
					} else {
						nestedHeader.frozen = false;
					}
					// reset frozen state whenever nested headers are selected
					nestedHeader.frozen = false;
				}
			});

			// if one of the earlier child nested field was selected and frozen, set the current selected nested field frozen to true
			if(orderedHeader.nested_headers.mapBy('selected').length === 2 && (orderedHeader.nested_headers[0]?.frozen || orderedHeader.nested_headers[1]?.frozen)) {
				orderedHeader.nested_headers.forEach(nestedHeader => nestedHeader.frozen = true);
			}

		} else {

			// parent header with nested headers was selected
			if(orderedHeader.nested_headers.length) {

				// for parent header
				if(this.orderedCount < this.maxSelection) {
					orderedHeader.selected = true;
					orderedHeader.frozen = false;
					this.orderedCount++;
				}

				// for each nested header under parent header
				orderedHeader.nested_headers.forEach(nestedHeader => {
					if(!nestedHeader.selected && this.orderedCount < this.maxSelection) {
						nestedHeader.selected = true;
						nestedHeader.frozen = false;
						this.orderedCount++;
					} else if(nestedHeader.selected) {

						// if nested child is selected and frozen, then set same frozen state to parent if selected
						if(nestedHeader.frozen && orderedHeader.selected) {
							orderedHeader.frozen = true;
						} else {
							nestedHeader.frozen = false;
						}
					}
				});

			}
			// parent header without nested headers
			else if(this.orderedCount < this.maxSelection) {
				orderedHeader.selected = true;
				orderedHeader.frozen = false;
				this.orderedCount++;
			}
		}
		// handle header for this.orderedHeaders models
		// END
	}

	removeHeaderFromList({ name }) {
		let headerName = name;
		let nestedHeaderRemoved = false;

		// check if selected header is a nested header
		if(name in this.nestedChildHeaders) {
			nestedHeaderRemoved = true;
			headerName = this.nestedChildHeaders[name];
		}

		let orderedHeader = this.orderedHeaders.findBy('name', headerName);
		let selectedHeader = this.selectedHeaders.findBy('name', headerName);

		// START
		// handle header for this.selectedHeaders models

		// removed header was a nested header
		if(nestedHeaderRemoved) {
			selectedHeader.nested_headers.forEach(nestedHeader => {
				if(nestedHeader.name === name && nestedHeader.selected) {
					nestedHeader.selected = false;
					this.selectedCount--;
				}
			});
		} else {
			// parent header with nested headers was removed
			if(selectedHeader.nested_headers.length) {

				// for parent
				if(selectedHeader.selected) {
					selectedHeader.selected = false;
					this.selectedCount--;
				}

				// for each nested header under parent header
				selectedHeader.nested_headers.forEach(nestedHeader => {
					if(nestedHeader.selected) {
						nestedHeader.selected = false;
						this.selectedCount--;
					}
				});

			}
			// parent header without nested headers
			else if(selectedHeader.selected){
				selectedHeader.selected = false;
				this.selectedCount--;
			}
		}
		// END

		// START
		// handle header for this.orderedHeaders models

		// removed header was a nested header
		if(nestedHeaderRemoved) {
			orderedHeader.nested_headers.forEach(nestedHeader => {
				if(nestedHeader.name === name && nestedHeader.selected) {
					nestedHeader.selected = false;
					nestedHeader.frozen = false;
					this.orderedCount--;
				}
			});
		} else {
			// parent header with nested headers was removed
			if(orderedHeader.nested_headers.length) {

				// for parent
				if(orderedHeader.selected) {
					orderedHeader.selected = false;
					orderedHeader.frozen = false;
					this.orderedCount--;
				}

				// for each nested header under parent header
				orderedHeader.nested_headers.forEach(nestedHeader => {
					if(nestedHeader.selected) {
						nestedHeader.selected = false;
						nestedHeader.frozen = false;
						this.orderedCount--;
					}
				});

			}
			// parent header without nested headers
			else if(orderedHeader.selected) {
				orderedHeader.selected = false;
				orderedHeader.frozen = false;
				this.orderedCount--;
			}
		}
		// END
	}

	moveSelectedHeaderToEnd(orderedHeader) {
		let moveToEnd = true;

		if(orderedHeader.nested_headers.length) {
			orderedHeader.nested_headers.forEach(nestedHeader => {
				// do not move the parent to end, if one of the nested header is selected,
				if(nestedHeader.selected) {
					moveToEnd = false;
				}
			});
		}

		// if nested field parent is already present in this.orderedHeaders and selected do not move to end
		if(orderedHeader.selected && orderedHeader.nested_headers.length) moveToEnd = false;

		if(moveToEnd) {
			// method chaining not possible
			this.orderedHeaders.removeObject(orderedHeader);
			this.orderedHeaders.pushObject(orderedHeader);
		}
	}

	moveFrozenHeadersToTop() {
		let frozenHeaders = [];

		this.orderedHeaders.forEach(header => {
			if(header.frozen) frozenHeaders.push(header);

			// parent not frozen (but can be selected), check if one of nested headers are frozen or selected
			if(!header.frozen && header.nested_headers.length) {
				let nestedHeaderFrozen = false;

				header.nested_headers.forEach(nestedHeader => {
					if(nestedHeader.selected) {
						if(nestedHeader.frozen) nestedHeaderFrozen = true;

						// update parent position based on child position, if parent not selected or parent selected but not frozen
						if(nestedHeaderFrozen || !header.selected) {
							header.position = nestedHeader.position;
						}
					}
				});

				// if one of nested headers are frozen, push the parent header
				if(nestedHeaderFrozen) frozenHeaders.push(header);
			}
		});

		// remove frozen headers from orderedHeaders and add them to front of array
		// dynamic removal during loop causes indexes to change, so performing this separately
		frozenHeaders.forEach(header => {
			this.orderedHeaders.removeObject(header);
		});

		frozenHeaders = A(frozenHeaders).sortBy('position');

		let sortedHeaders = A(this.orderedHeaders.filter(header => {
			let nestedHeaderSelected = false;
			if(header.nested_headers.length) {
				header.nested_headers.forEach(nestedHeader => {
					if(nestedHeader.selected) {
						nestedHeaderSelected = true;
					}
				});
			}
			if(header.selected || nestedHeaderSelected) return header;
		})).sortBy('position');

		sortedHeaders.forEach(header => this.orderedHeaders.removeObject(header));

		this.orderedHeaders = A([...frozenHeaders, ...sortedHeaders, ...this.orderedHeaders]);
	}

	updatePositions(list) {
		let position = 1;
		list.forEach(header => {
			header.position = position;
			if(header.nested_headers) {
				header.nested_headers.forEach(nestedHeader => {
					nestedHeader.position = position;
				});
			}
			position++;
		});
	}

	getHeaders() {
		let position = 0;

		let positions = {};
		let frozenColumns = [];

		this.updatePositions(this.orderedHeaders);

		this.moveFrozenHeadersToTop();

		this.orderedHeaders.forEach((header) => {
			// parent with nested headers
			if(header.nested_headers.length) {
				let nestedHeaderSelected = false;
				let getCurrentPosition = position;

				if(header.selected) {
					positions[header.name] = getCurrentPosition + 1;
					if(header.frozen) frozenColumns.push(header.name);
				}

				let nestedChildFrozen = false;
				header.nested_headers.forEach(nestedHeader => {
					if(nestedHeader.selected) {
						nestedHeaderSelected = true;
						// increment same position for both the nested headers
						positions[nestedHeader.name] = getCurrentPosition + 1;

						// if child is selected and frozen or parent is frozen
						if(nestedHeader.frozen || header.frozen) {
							nestedChildFrozen = true;
							frozenColumns.push(nestedHeader.name);
						}
					}
				});

				// Ensure to freeze siblings when one of the child is already frozen
				// Scenario: Separating nested columns via drag-drop and saving in col.cust dropdown
				if(nestedChildFrozen && !header.frozen) {
					header.nested_headers.forEach(nestedHeader => {
						if(!frozenColumns.includes(nestedHeader.name)) {
							frozenColumns.push(nestedHeader.name);
						}
					});
				}

				if(header.selected || nestedHeaderSelected) ++position;

			}
			// for headers without nested headers
			else if(header.selected) {
				positions[header.name] = ++position;
				if(header.frozen) frozenColumns.push(header.name);
			}
		});

		return [positions, frozenColumns];
	}

	@(task(function* () {
		let skipHeader;
		let [positions, frozenColumns] = this.getHeaders();

		for(skipHeader in this.skipHeaders) {
			positions[skipHeader] = positions[this.skipHeaders[skipHeader]];
			frozenColumns.push(skipHeader);
		}

		if (this.args.keepCustomizationInLocal) {
			this.moduleViewTableCutomization.set(
				`${this.config.module}::${this.currentAccount.id}::${this.currentUser.userId}`,
				{ columns: positions, frozen_columns: frozenColumns }
			);
			this.onColumnsPrefSuccess(this.args.headers, positions, frozenColumns);
		} else if ( this.args.sendCustomizationonUpdate ) {
			this.args.columnCustomizerCallback({ headers: this.headers, columns: positions, frozen_columns: frozenColumns });
		} else {
			let params = {
				columns: positions,
				frozen_columns: frozenColumns
			};
			if(this.args.workspaceId){
				params['workspace_id'] = this.args.workspaceId;
			}
			const tableHeadersPreferenceSaveURL = this.config.tableHeadersPreferenceSaveURL || `${underscore(this.config.modulePlural)}/headers`;
			yield this.fetch.request(tableHeadersPreferenceSaveURL, {
				method: 'POST',
				body: params,
				headers: this.requestHeader.headers
			}).then(({ headers }) => {
				if (this.config.useTranslationForHeaders) {
					headers.forEach(header => {
						if (header.key) {
							const translationKey = `${this.config.headersTranslationSuffix}${header.key}`;
							if (this.intl.exists(translationKey)) {
								header.label = this.intl.t(translationKey);
							}
						}
					})
				}
				this.onColumnsPrefSuccess(headers, positions, frozenColumns);
			}).catch(() => {
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			});
		}
	}).drop()) saveTableColumnsPreference;

	onColumnsPrefSuccess(headers, positions, frozenColumns) {
		!this.saveTableViewPreference.isRunning && this.args.dropdown.actions.close();

		headers = headers.map((header) => (header.id = header.name) && header);

		if (this.args.keepCustomizationInLocal) {
			updateHeaderModel(this.store, this.config.module, headers, positions, frozenColumns);
		} else {

			// 1. Remove stale before push payload, to avoid mixing of stale and new data, in case of multi workspace data
			const currentHeaders = headers.map(header => header.id);
			let removedHeaders = this.store.peekAll(`${this.config.module}TableHeader`).filter(header => {
				if(!currentHeaders.includes(header.id)) return header;
			});
			removedHeaders.forEach(header => this.store.unloadRecord(header));

			// 2. Update store with new data
			this.store.pushPayload({ [`${this.config.module}TableHeaders`]: headers });
		}

		// Refresh table
		this.args.columnCustomizerCallback({
			headers: this.store.peekAll(`${this.config.module}-table-header`),
			updateModel: true
		});

		// Visual & a11y confirmation to user
		this.flashMessages.success(this.intl.t('fs.common.column_customizer.updated'));
		AllyUtils.announceInLiveRegion('#live-region-table-content', this.intl.t('fs.common.module_views.ally_labels.view_table_headers_changed'));
	}

	@(task(function* () {
		if (this.args.keepCustomizationInLocal) {
			this.moduleViewViewPreference.set(
				`${this.config.module}::${this.currentAccount.id}::${this.currentUser.userId}`,
				{ view_preference: this.viewPreference }
			);
			this.onViewPreferenceSuccess();
		} else {
			const tableViewPreferenceURL = this.config.tableViewPreferenceURL || `${underscore(this.config.modulePlural)}/set_view_preference`;
			yield this.fetch.request(tableViewPreferenceURL, {
				method: 'PUT',
				body: {
					view_preference: this.viewPreference
				},
			}).then(() => {
				this.onViewPreferenceSuccess()
			}).catch(() => {
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			});
		}

	}).drop())
	saveTableViewPreference;

	onViewPreferenceSuccess(){
		!this.saveTableColumnsPreference.isRunning && this.args.dropdown.actions.close();
		this.currentUser.setPreferredTableView(underscore(this.config.module), this.viewPreference);
		// modify table css
		this.args.viewPreferenceCallback(this.viewPreference);
		this.flashMessages.success(this.intl.t('fs.common.column_customizer.table.view_preference_updated'));

		AllyUtils.announceInLiveRegion('#live-region-table-content', this.intl.t('fs.common.module_views.ally_labels.view_table_type_changed'));
	}

	@action
	savePreferences() {
		if(this.viewPrefCustomized) {
			this.saveTableViewPreference.perform();
		}

		if(this.columnsCustomized) {
			this.saveTableColumnsPreference.perform();
		}

		if(!this.isTaskRunning) {
			this.args.dropdown.actions.close();
		}
	}

	@action
	toggleFreeze({ name }) {
		let headerName = name;
		let nestedHeader = false;

		// nested header was frozen
		if(name in this.nestedChildHeaders) {
			nestedHeader = true;
			headerName = this.nestedChildHeaders[name];
		}

		// get parent header
		let orderedHeader = this.orderedHeaders.findBy('name', headerName);

		if ( orderedHeader.disableReorder ) {
			// Disable unFreeze event if the field is locked
			return;
		}
		this.columnsCustomized = true;

		if(nestedHeader) {
			orderedHeader.nested_headers.forEach(header => {
				if(header.name === name) header.frozen = !header.frozen;
			});
		} else {
			// parent was selected
			if(orderedHeader.nested_headers.length) {
				orderedHeader.frozen = !orderedHeader.frozen;
				orderedHeader.nested_headers.forEach(header => {
					// set parent frozen state to nested headers
					header.frozen = orderedHeader.frozen;
				});
			} else {
				orderedHeader.frozen = !orderedHeader.frozen;
			}
		}
	}

	@action
	closeColumnCustomizerDropdown() {
		// reset with current user view preference or default view
		this.setViewPreference(this.currentUser.getPreferredTableView(underscore(this.config.module)) || this.defaultView);
		this.dropdown.actions.close();
	}

	@action
	setViewPreference(view) {
		this.viewPreference = view;
		this.viewPrefCustomized = true;
		this.args.viewPreferenceCallback(view);
	}

	@action
	searchHeaders(e) {
		run.later(() => {
			if(document.querySelectorAll('.module-table-selection-headers > .module-table-header').length > 0) {
				this.hasResults = true;
			} else {
				this.hasResults = false;
			}
		}, 500);

		//eslint-disable-next-line
		debounce(this, () => (this.searchTerm = e.target.value), COLUMN_CUSTOMIZER.TABLE_HEADERS_SEARCH_DEBOUNCE);
	}

	@action
	resetSearchHeaders(e) {
		e.preventDefault();
		e.stopPropagation();
		this.searchTerm = '';
		// Also clear the input field value
		const searchInput = document.querySelector('.search-headers input');
		if (searchInput) {
			searchInput.value = '';
		}
	}

	@action
	toggleHeader(header, e) {
		this.columnsCustomized = true;

		if(e.target.checked) {
			this.addHeaderToList(header);
		} else {
			this.removeHeaderFromList(header);
		}
	}

	@action
	removeHeader(header) {
		this.columnsCustomized = true;
		this.removeHeaderFromList(header);
		this.columnCustomizer.onColumnRemoved(this.orderedHeaders.filter(_header => _header.selected));
	}

	// template compute actions
	@action
	disableHeader(header) {
		let canSelect = this.selectedCount < this.maxSelection;
		return header.fixed || !canSelect;
	}

	@action
	isNestedHeaderFrozen(nestedHeaders) {
		let isFrozen = false;
		nestedHeaders.forEach(nestedHeader => {
			if(nestedHeader.frozen) isFrozen = true;
		});
		return isFrozen;
	}

	@action
	filterHeaders(name) {
		let selectedHeader;
		let isChildField = false;
		let isParentField = false;

		if(!isEmpty(this.searchTerm)) {

			// check if selected header is a nested header
			if(name in this.nestedChildHeaders) {
				name = this.nestedChildHeaders[name];
			}

			selectedHeader = this.selectedHeaders.findBy('name', name);

			isParentField = selectedHeader.label.toLowerCase().includes(this.searchTerm.toLowerCase());

			if(!isParentField && selectedHeader.nested_headers) {
				selectedHeader.nested_headers.forEach(nestedHeader => {
					if(nestedHeader.label.toLowerCase().includes(this.searchTerm.toLowerCase())) {
						isChildField = true;
					}
				});
			}
		}

		if(isEmpty(this.searchTerm) || isParentField || isChildField) return true;
		return false;
	}

	@action
	getNestedChildrenCountForProperty(nestedHeaders, property) {
		return nestedHeaders.filterBy(property).length > 0;
	}
	// template compute actions

	// drag handlers
	@action
	dragEndAction(reOrderedHeaders) {
		this.columnsCustomized = true;

		let reOrderedHeadersNames = A(reOrderedHeaders).mapBy('name');
		let updatedHeaders = A([]);
		this.orderedHeaders.forEach(header => {
			if(!reOrderedHeadersNames.includes(header.name)) {
				updatedHeaders.pushObject(header);
			}
		});
		this.orderedHeaders = A([...reOrderedHeaders, ...updatedHeaders]);
	}
	// drag handlers

	// accessibility
	@action
	handleDropdownFocus() {
		if(document.activeElement.classList.contains('focus-indicator-bottom')) {
			this.args.canCustomizeViewPreference ? document.querySelector('.table-view-type.active input')?.focus() : document.querySelector('.search-headers input')?.focus()
		} else if(document.activeElement.classList.contains('focus-indicator-top')) {
			document.querySelector('.column-customizer-footer-buttons .btn-primary')?.focus();
		}
	}

	@action
	updateFocus() {
		run.next(() => {
			this.args.canCustomizeViewPreference ? document.querySelector('.table-view-type.active input')?.focus() : document.querySelector('.search-headers input')?.focus();
		});
	}
	// accessibility

	@action
	onHeadersUpdate(headers) {
		this.headers = headers;
		// reset selected and ordered count
		this.selectedCount = 0;
		this.orderedCount = 0;
		this.setSelectedCount();

		// Refresh is called if new items are added to the selected/ordered list.
		this.columnsCustomized = true;
		this.orderedHeaders = this.genHeadersModel();
		this.selectedHeaders = this.genHeadersModel();
	}

	willDestroy() {
		super.willDestroy(...arguments);
		this.columnCustomizer.off(COLUMN_CUSTOMIZER_EVENTS.REFRESH_DATA, this.onHeadersUpdate);
		this.columnCustomizer.off(COLUMN_CUSTOMIZER_EVENTS.CLOSE, this.closeColumnCustomizerDropdown);
		this.columnCustomizer.onDestroy();
	}
}
