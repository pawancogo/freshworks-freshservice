import TrackRenderTime from 'freshservice/components/track-render-time/component';

import { tracked } from '@glimmer/tracking';
import { run } from '@ember/runloop';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { A, isArray } from '@ember/array';
import { underscore } from '@ember/string';
import { assert } from '@ember/debug';
import { reads } from 'macro-decorators';
import { storageFor } from 'ember-local-storage';

import { isEqual, isPresent } from '@ember/utils';
import { setEventListener, swapElements } from 'freshservice/utils/dom-utils';
import { updateHeaderModel, columnsInViewport, isDragDropFreezeCompatible } from 'freshservice/utils/ember-table-utils';
import { hookDynamicBannerBasedCalc } from 'freshservice/utils/common';

const DEFAULT_PER_PAGE = 30;
const DIR_ASCENDING = 'asc';
const DIR_DESCENDING = 'desc';
const TABLE_PAGINATION_PER_PAGE =  [30, 50, 80, 100];

export default class EmberTableComponent extends TrackRenderTime {
	config = this.args.config;
	canCustomizeColumns = isPresent(this.args.canCustomizeColumns)
		? this.args.canCustomizeColumns
		: true;
	canCustomizeViewPreference = isPresent(this.args.canCustomizeViewPreference)
		? this.args.canCustomizeViewPreference
		: true;
	sortType = this.args.tableSortType || 'header';
	hasSortableTableHeader = this.sortType === 'header' || this.sortType === 'header-dropdown';
	showSortDropdown = this.sortType === 'dropdown' || this.sortType === 'header-dropdown';
	rowGreyOutConditions = this.args.rowGreyOutConditions || [];
	rowBoldConditions = this.args.rowBoldConditions || [];
	enableDragDropFreezeColumns = this.args.enableDragDropFreezeColumns || false;
	showSelectAllLabelOnSelected = this.args.showSelectAllLabelOnSelected || true;
	showSelectAllLabelOnUnSelected = this.args.showSelectAllLabelOnUnSelected || true;

	// Not enabled by default in any of the existing tables
	// When enabling, in case of issues - refer https://github.com/Addepar/ember-table/issues/820
	enableReorder = this.args.enableReorder || false;

	tableEl = null;

	@service intl;
	@service fetch;
	@service store;
	@service currentAccount;
	@service currentUser;
	@service flashMessages;
	@service('request-header') requestHeaderService;
	@service('keyboard-shortcuts.table-shortcuts') tableShortcutsService;

	@storageFor('module-view/table-customization') moduleViewCustomizedColumns;

	@tracked selectedRows = A([]);
	@tracked selectedIndex = 0;
	@tracked viewPreference = this.config.module && this.currentUser.getPreferredTableView(underscore(this.config.module)) || 'table'; // 'table' | 'compact'
	@tracked sortColumns = [];

	// Tracking the current resizing column, to pass as cell component options
	@tracked resizingColumn = {};

	// Default sort attribute and direction
	@tracked sortedColumns = [
		{
			valuePath: this.getColumnData('sortKey', this.args.sortBy)?.valuePath,
			isAscending: isEqual(this.args.sortDirection, DIR_ASCENDING),
		},
	];

	// row highlight marker needed ?
	@reads('currentUser.preferences.shortcuts_enabled') isKeyboardShortcutsEnabled;
	@reads('currentUser.isRtl') isRtl;

	get nameForTrackingRenderTime()  {
		return this.args?.module ? this.args?.module + '_ember_table_component' : null;
	}

	get id() {
		return this.args.id || 'ember-table-component';
	}

	get container() {
		return `#${this.id}`;
	}

	get perPageRecords() {
		return this.args.perPageRecords || DEFAULT_PER_PAGE;
	}

	get tablePerPageCounts() {
		return TABLE_PAGINATION_PER_PAGE;
	}

	get VCConfig() {
		return {
			bufferSize: this.args.bufferSize || 20,
			staticHeight: this.args.staticHeight || false,
			estimateRowHeight: this.viewPreference === 'compact' ? 40 : 56
		}
	}

	get topLevelWrapperClass() {
		const wrapperClass = this.args.wrapperClass;
		return this.args.noRowSelectable
			? `${wrapperClass} no-row-selection`
			: wrapperClass;
	}

	get tableWrapClass() {
		let classNames = ['ember-table-wrap', this.args?.loadingClass || '', this.viewPreference];

		!this.args.customRowSelectionCheckbox && classNames.push('default-checkbox-selection');
		this.args.showBanner && classNames.push('has-info-banner');

		return classNames.join(' ');
	}

	get totalRecords() {
		return this.args.meta?.count || 0;
	}

	get isAllSelected() {
		// all ?
		return (
			this.args.hasSelection &&
			this.selectedRows.length === this.args.rows?.length
		);
	}

	// this.args.renderSelectAllCheckBox -- can contain feature/ability checks
	get renderSelectAllCheckBox() {
		return this.args.renderSelectAllInline ? false : isPresent(this.args.renderSelectAllCheckBox)
			? this.args.renderSelectAllCheckBox && this.totalRecords > 0
			: this.totalRecords > 0;
	}

	get totalPages() {
		return Math.ceil(this.totalRecords / this.perPageRecords);
	}

	// Disable table hor.scroll when there are more number of fixed columns than the viewport width
	get blockTableScrollX() {
		let { isAllColsInViewportFixed } = columnsInViewport(this.args.columns);
		return isAllColsInViewportFixed;
	}

	/**
	 * For sorted columns that are not selected as part of column customier
	 */
	get isSortValuePathPresent() {
		return isPresent(this.sortedColumns?.[0].valuePath);
	}

	/**
	 * This is applicable for header sort option table only
	 * To Ember table we can pass custom sort call back function.
	 * If function not passed null need to send to avoid table sorting,
	 * 	i.e. inside table itself row will get sorted and also response from api wont work properly.
	 * Ref: Server-side sorting only - https://github.com/Addepar/ember-table/issues/913
	 */
	get sortFunction() {
		return this.args.sortFunction || null;
	}

	get isModernUI() {
		return window.mode === 'modern-ui';
	}
	  
	constructor() {
		super(...arguments);

		this.setSelectedRows();

		this.setSortColumns();
		this.bindKeyboardShortcutsContext();

		this.tableAdjustHandler = () => run.next(() => this.setupFixedColumnsDragHandleEvents());

		// As the reset handlers cannot be exposed to the root level,
		// adding a custom event to trigger from outside of the component scope
		setEventListener(window, 'table-adjust', this.tableAdjustHandler);

		if (!this.args.disableScrollToTop) {
			window.scrollTo(0, 0); // Scroll to top on table load
		}
	}

	@action
	setSelectedRows(){
		if(this.args.selectedRowIds){
			this.selectedRows = A(this.args.rows.filter(row => this.args.selectedRowIds.includes(row.id)) || []);
		}
	}

	//When columns and their configurations change(for ex : archived view can support only few column sorting unlike other views or when headers get changed b/w WS)
	@action
	onColumnsConfigChange() {
		this.setSortColumns();
	}

	setSortColumns() {
		if(this.sortType === 'header-dropdown') {
			assert(
				`'sortableColumns' is required if @tableSortType == 'header-dropdown'`,
				isPresent(this.args.sortableColumns)
			);
			this.sortColumns = this.args.sortableColumns;
		} else if (this.sortType === 'dropdown') {
			assert(
				"'sortColumns' is required if @tableSortType == 'dropdown'",
				isPresent(this.args.sortColumns)
			);
			this.sortColumns = this.args.sortColumns;
		} else {
			this.sortColumns = this.args.columns;
		}
	}

	bindKeyboardShortcutsContext() {
		// Setting context for shortcuts service
		this.tableShortcutsService.context = {
			prevPage: this.prevPage,
			nextPage: this.nextPage,
			viewActiveRow: this.viewActiveRow,
			selectARow: this.selectARow,
			selectAllRow: this.selectAllRow,
			prevRow: this.prevRow,
			nextRow: this.nextRow,
		};
	}

	selectRows(selectedRows) {
		if (isArray(selectedRows)) {
			// default checkbox mode
			this.selectedRows = A(selectedRows);
		} else {
			// custom checkbox component mode
			if (selectedRows.isChecked) {
				this.selectedRows.pushObject(selectedRows);
			} else {
				const index = this.selectedRows.findIndex(
					(r) => r.id === selectedRows.id
				);
				this.selectedRows.removeAt(index);
			}
		}

		this.args.rowSelectionCallback?.(this.selectedRows);
	}

	getColumnData(attr, value) {
		let sortColumns = (this.sortType === 'header-dropdown') ? this.args.sortableColumns : this.args.columns;
		return sortColumns.find((column) => column[attr] === value);
	}

	invokePageNav(page) {
		this.selectedRows = A([]);
		this.args.setPageNav?.({ page });
		window.scrollTo(0, 0);
	}

	saveFixedColumns(endColumnIndex, dragDir) {

		let argsHeaders = [...this.args.headers.map(h => h.toJSON())];

		let selectedHeaders = argsHeaders.reduce((res, h) => {
			if (h.selected && h.position) {
				res.push(h);
			}
			if (h.nested) {
				let selected = h.nested.filter((nh) => nh.selected && nh.position);
				res.push(...selected);
			}
			return res;
		}, []);
		selectedHeaders = selectedHeaders.sort((h1, h2) => (h1.position > h2.position ? 1 : -1)) // position asc

		// Param 1
		const positions = selectedHeaders.reduce((res, h) => {
				res[h.name] = h.position;
				h.nested && h.nested.forEach((nh) => nh.selected && (res[nh.name] = nh.position));
				return res;
			}, {});

		const validRangeCondition = (_, i) =>
			dragDir === 'left' ? i < endColumnIndex : i <= endColumnIndex;

		// Param 2
		const frozenCols = [...this.tableEl.querySelectorAll('thead tr th')]
			.filter(validRangeCondition)
			.map((h) => h.getAttribute('data-name'))
			.filter((c) => !['isSelected', 'dragHandle'].includes(c)); // skip checkbox cell & drag-handle cell
		frozenCols.includes('ticket_subject') && frozenCols.push('display_id'); // TCPR specific

		const onSaveFailure = () => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));

			// Rollback last updates
			argsHeaders.forEach(
				(h) => h.hasDirtyAttributes && h.rollbackAttributes()
			);
			this.args.columnCustomizerCallback({ headers: argsHeaders, updateModel: false });
		};

		const performSave = () => {
			if(this.args.keepCustomizationInLocal) {
				this.moduleViewCustomizedColumns.set(
					`${this.config.module}::${this.currentAccount.id}::${this.currentUser.userId}`,
					{ columns: positions, frozen_columns: frozenCols }
				);
				this.onHeadersSaveSuccess(argsHeaders, positions, frozenCols);
			} else {
				let params = {
					columns: positions,
					frozen_columns: frozenCols
				};
				if(this.args.workspaceId){
					params['workspace_id'] = this.args.workspaceId;
				}
        // Add tableHeadersPreferenceSaveURL for hyphenated module names. Ensure to include the Headers API URL in the config
				const tableHeadersPreferenceSaveURL = this.config.tableHeadersPreferenceSaveURL || `${underscore(this.config.modulePlural)}/headers`;
				
				this.fetch
					.request(tableHeadersPreferenceSaveURL, {
						method: 'POST',
						headers: this.requestHeaderService.headers,
						body: params
					}).then(( { headers }) => {
						this.onHeadersSaveSuccess(headers, positions, frozenCols);
					}).catch(onSaveFailure.bind(this));
			}
		}

		run.next(performSave.bind(this));

		// Do an optimistic eager update to keep UI in-sync, until the BE call actually resolves
		const setFrozenAttr = (header) => (header.frozen = frozenCols.includes(header.name));
		argsHeaders.forEach((header) => {
			setFrozenAttr(header);
			header.nested && header.nested.forEach(setFrozenAttr);
		});

		if(this.args.keepCustomizationInLocal) {
			//Eager update UI to reflect UI changes. Only if data is backend persist.
			this.args.columnCustomizerCallback({
				headers: argsHeaders,
				updateModel: false,
			});
		}
	}

	onHeadersSaveSuccess(headers, positions, frozenCols) { // updated headers
		headers = headers.map((header) => (header.id = header.name) && header);

		if(this.args.keepCustomizationInLocal) {
			updateHeaderModel(this.store, this.config.module, headers, positions, frozenCols);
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
			updateModel: false,
		});

		// No success toastr or a11y live region, needed for drag-drop save
	}

	setupFixedColumnsDragHandleEvents() {

		if (!this.enableDragDropFreezeColumns) {
			return;
		}

		this.tableEl?.querySelectorAll('th, td').forEach((cell) => {
			const isDragHandle = cell.classList.value?.includes('drag_handle_');

			if (isDragHandle) { 	// is drag handle ? set attrs and attach initial mousedown event
				setEventListener(cell, 'mousedown', this.mouseDownHandler);
			} else {
				cell.removeEventListener('mousedown', this.mouseDownHandler); // clean up stale events
			}
		});
	}

	/**
	 * Initiates the drag-drop freeze column interaction in the table view
	 *
	 * -> Has flag based control & false drop detection, to avoid redundant BE call,
	 * -> Cross browser & RTL compatible
	 */
	initDragDropFreezeColumns() {
		let draggingEl = null;
		let draggingColumnIndex = -1;
		let endColumnIndex = -1;
		let placeholder = null;
		let cloneList = null;
		let isDraggingStarted = false;
		let dragDirection;
		let didColumnReorderHappened = false; // to skip false drags
		let hiddenColumns = 0; // those that are scrolled under the frozen columns

		const browserWidth = window.innerWidth;

		/**
		 * Check if `nodeA` is on the left of `nodeB`
		 * @param {HTMLElement} nodeA
		 * @param {HTMLElement} nodeB
		 * @returns true if nodeA is left of nodeB, false otherwise
		 */
		const isOnLeft = function (nodeA, nodeB) {
			const midpoint = (node) => {
				let { left, width } = node.getBoundingClientRect();
				return UTILS.getRelativeToBrowser(left + width / 2);
			};
			return this.isRtl
				? midpoint(nodeB) < midpoint(nodeA)
				: midpoint(nodeA) < midpoint(nodeB);
		};

		/* RTL aware direction utils */
		const UTILS = {
			getDir: () => (this.isRtl ? 'right' : 'left'),
			getLeft: (node) => {
				const { left, right } = node.getBoundingClientRect();
				return this.isRtl ? (browserWidth - right) : left;
			},
			getRight: (node) => {
				const { left, right } = node.getBoundingClientRect();
				return this.isRtl ? (browserWidth - left) : right;
			},
			getRectX: (node) => {
				const { left, right } = node.getBoundingClientRect();
				return this.isRtl ? right : left;
			},
			getRelativeToBrowser: (val) => (this.isRtl ? browserWidth - val : val),
			getRelativeToTable: (val) =>
				(this.isRtl ? this.tableEl.offsetWidth - val : val),
		};

		const cloneTable = function (table) {
			cloneList = document.createElement('div');
			cloneList.classList.add('clone-list');
			cloneList.style.position = 'absolute';

			table.parentNode.insertBefore(cloneList, table);

			const originalHeaderCells = [...table.querySelectorAll('th')];
			const dragHandle = originalHeaderCells.find((h) =>
				h.className.includes('drag_handle_')
			);
			const dragHandleBounds = UTILS.getRight(dragHandle);

			originalHeaderCells.forEach((headerCell) => {
				const hLeft = UTILS.getLeft(headerCell);
				const hBounds = UTILS.getRight(headerCell);
				const isFixedCell = headerCell.classList.contains('is-fixed-left');

				const beginClone = (options = {}) => {
					const setWidth = (el) => {
						const width = options.partialWidthClone
							? (hBounds - dragHandleBounds)
							: headerCell.offsetWidth;

						el.style.width = `${width}px`;
					};

					let listItem = document.createElement('div');
					listItem.classList.add('draggable');

					let cloneTable = document.createElement('table');
					cloneTable.setAttribute('class', 'clone-table');
					setWidth(cloneTable);
					cloneTable.style.height = window.getComputedStyle(table).height;

					// Cloning only the table header cell for width data !! Skip table body cells.
					let newTh = headerCell.cloneNode(true);
					setWidth(newTh);
					newTh.style.height = `${headerCell.offsetHeight}px`;
					headerCell.className.includes('drag_handle_') &&
						newTh.classList.add('dh');

					let newRow = document.createElement('tr');
					newRow.appendChild(newTh);
					cloneTable.appendChild(newRow);
					listItem.appendChild(cloneTable);
					cloneList.appendChild(listItem);
				};

				if (isFixedCell) {
					/* fixed cell, fully visible -> proceed with clone */
					beginClone();
				} else {
					const isHidden = hBounds <= dragHandleBounds;
					const isFullyVisible = hLeft >= dragHandleBounds;
					const isPartiallyVisible = hLeft < dragHandleBounds && dragHandleBounds < hBounds;

					if (isHidden) {

						/* scrolled under fixed cols, not visible -> skip clone (but persist for endIndex calc) */
						hiddenColumns++;
						return;
					} else if (isFullyVisible) {

						beginClone();
					} else if (isPartiallyVisible) {

						/* partially visible, -> proceed with clone with only visible width */
						beginClone({ partialWidthClone: true });
					}
				}
			});
		};

		/******************************************/

		const mouseDownHandler = function (e) {
			e.preventDefault();

			if (!e.target?.classList.contains('draggable')) {
				return;
			}

			const table = this.tableEl;
			let srcElementsList = null;

			if (e.target.nodeName === 'TH') {
				srcElementsList = [...table.querySelectorAll('th')];
			} else if (e.target.nodeName === 'TD') {
				srcElementsList = [...e.target.closest('tr').children];
			}

			draggingColumnIndex = srcElementsList.indexOf(e.target);

			/* Attach the required event listeners for subsequent move & up actions */
			setEventListener(document, 'mousemove', this.mouseMoveHandler);
			setEventListener(document, 'mouseup', this.mouseUpHandler);
		};
		this.mouseDownHandler =	this.mouseDownHandler || mouseDownHandler.bind(this);

		/******************************************/

		const mouseMoveHandler = function (e) {
			e.preventDefault();

			/* Do not respond to `mousemove` event outside table (actual & cloned) */
			const parentEl = e.target?.closest?.('.clone-list') || e.target?.closest?.('.ember-table');
			const isValidParent = isPresent(parentEl);

			if (!isValidParent) {
				doCleanUp();
				return false;
			}

			const table = this.tableEl;

			// To clear out initial focus styles (focus style before drag start)
			let dragHandleFromEvent = e.target.closest('[class*=drag_handle]');
			dragHandleFromEvent?.classList.add('no-focus');

			if (!isDraggingStarted) {
				isDraggingStarted = true;

				/* Clone the entire table to track the cell positions */
				cloneTable.call(this, table);

				/* Capture the current dragging element */
				draggingEl = [...cloneList.children][draggingColumnIndex];
				draggingEl.classList.add('dragging');

				/* Create a placeholder element to fill the dragging element space */
				placeholder = document.createElement('div');
				placeholder.classList.add('placeholder');
				draggingEl.parentNode.insertBefore(placeholder, draggingEl.nextSibling);
				placeholder.style.top = '0px';
				placeholder.style.width = '2px';
				placeholder.style.height = window.getComputedStyle(table).height; // in px
			}

			/* Set position for dragging element */
			draggingEl.style.position = 'absolute';
			draggingEl.style.top = '0px'; // Keeps the dragging line stretched full height
			draggingEl.style.width = '2px';
			draggingEl.style.height = window.getComputedStyle(this.tableEl).height; // in px

			/* Update dragging element position */
			let clientX = UTILS.getRelativeToBrowser(e.clientX);
			let parentRectX = UTILS.getRectX(parentEl);
			let y = UTILS.getRelativeToBrowser(parentRectX);
			let dir = UTILS.getDir(); // left | right
			let value = clientX - y;

			draggingEl.style.setProperty(dir, `${value}px`); // dynamic setting syntax

			/* Current order : prevEl | draggingEl | placeholder | nextEle */
			const prevEl = draggingEl.previousElementSibling;
			const nextEl = placeholder.nextElementSibling;

			const setPlaceholderPosition = (left) => {
				placeholder.style.position = 'absolute';
				left = UTILS.getRelativeToTable(left);
				let dir = UTILS.getDir(); // left | right
				placeholder.style.setProperty(dir, `${left}px`);
			};

			if (this.isRtl) {

				/* User moves AWAY from the origin axis (rail nav) [<--|] */
				if (nextEl && isOnLeft.call(this, draggingEl, nextEl)) {
					swapElements(placeholder, nextEl);
					swapElements(draggingEl, nextEl);
					setPlaceholderPosition(nextEl.offsetLeft);
					return;
				}

				/* User moves TOWARDS the origin axis (rail nav) 	[|-->] */
				if (prevEl && isOnLeft.call(this, prevEl, draggingEl)) {
					swapElements(draggingEl, placeholder);
					swapElements(prevEl, placeholder);
					setPlaceholderPosition(prevEl.offsetLeft + prevEl.offsetWidth);
				}

			} else {

				/* User moves TOWARDS the origin axis (rail nav)  [<--|] */
				if (prevEl && isOnLeft.call(this, draggingEl, prevEl)) {
					/**
					 * Current order: prevEl | draggingEl | placeholder
					 * New order: placeholder | prevEl | draggingEl
					 */
					swapElements(placeholder, draggingEl);
					swapElements(placeholder, prevEl);
					setPlaceholderPosition(prevEl.offsetLeft);
					return;
				}

				/* User moves AWAY from the origin axis (rail nav)  [|-->] */
				if (nextEl && isOnLeft.call(this, nextEl, draggingEl)) {
					/**
					 * Current order: draggingEl | placeholder | nextEl
					 * New order: nextEl | draggingEl | placeholder
					 */
					swapElements(nextEl, placeholder);
					swapElements(nextEl, draggingEl);
					setPlaceholderPosition(nextEl.offsetLeft + nextEl.offsetWidth);
				}
			}
		}; // -- mousemove handler ends
		this.mouseMoveHandler =
			this.mouseMoveHandler || mouseMoveHandler.bind(this);

		/******************************************/

		const resetStates = () => {
			endColumnIndex = -1;
			didColumnReorderHappened = false;
			isDraggingStarted = false;
			hiddenColumns = 0;

			// To clear out initial styles (focus style before drag start)
			let dragHandleNoFocus = document.querySelectorAll('[data-name=dragHandle].no-focus');
			[...dragHandleNoFocus].forEach((el) => {
				el?.classList.remove('no-focus');
			})
		};

		const removeEventListeners = () => {
			document.removeEventListener('mousemove', this.mouseMoveHandler);
			document.removeEventListener('mouseup', this.mouseUpHandler);
		};

		/* Reset temp styles */
		const resetTempStyles = () => {
			draggingEl.classList.remove('dragging');
			['top', 'left', 'position', 'width'].forEach((attr) =>
				draggingEl.style.removeProperty(attr)
			);
		};

		const removePlaceholder = () => {
			/* Remove placeholder element */
			placeholder?.parentNode?.removeChild(placeholder);
		}

		const removeCloneList = () => {
			/* Remove the cloned temp list element */
			cloneList?.parentNode?.removeChild(cloneList);
		}

		const doCleanUp = () => {
			removePlaceholder();
			resetStates();
			removeEventListeners();
			resetTempStyles();
			removeCloneList();
		}

		const mouseUpHandler = function (e) {
			e.preventDefault();

			removePlaceholder();

			/* False drop detection */
			if (!draggingEl) {
				resetStates();
				removeEventListeners();
				return;
			}

			resetTempStyles();

			/* Get the end index */
			endColumnIndex = [...cloneList.children].indexOf(draggingEl);

			if (draggingColumnIndex === endColumnIndex) {
				/* False drop */
				didColumnReorderHappened = false;
				dragDirection = null;
			} else {
				didColumnReorderHappened = true;
				dragDirection = draggingColumnIndex > endColumnIndex ? 'left' : 'right';
			}

			/* Add hidden column offsets */
			if (dragDirection === 'right' && hiddenColumns > 0) {
				endColumnIndex += hiddenColumns;
			}

			removeCloneList();

			/**
			 * Instead of handling DOM manipulations manually after the drop event,
			 * (like insertion of the dropped column at the right place & setting the drag handle position)
			 * making use of the callback after BE save, to auto-update the tracked props (headers) in the parent component
			 * so that auto re-render will be triggered and the table is updated properly.
			 */

			didColumnReorderHappened &&
				this.saveFixedColumns(endColumnIndex, dragDirection);

			resetStates();
			removeEventListeners();
		}; // -- mouseUp handler ends
		this.mouseUpHandler = this.mouseUpHandler || mouseUpHandler.bind(this);

		this.setupFixedColumnsDragHandleEvents();
	} // -- initDragDropFreezeColumns() ends

	// use this default-state insert callback to setup elements, if necessary
	@action onDefaultStateInsert() {
		const tableOptionsEl = document.querySelector('.ember-table-wrapper .table-options');
		const filterToggleEl = document.querySelector('#view-query-form-trigger');

		const additionalTopSpacing = this.args.additionalTopSpacing || 0;

		hookDynamicBannerBasedCalc([
			{ el: tableOptionsEl, additionalTopSpacing }, 
			{ el: filterToggleEl, additionalTopSpacing }
		]);
	}

	@action onTableInsert(tableEl) {
		this.setSelectedRows();

		// NOTE : Before enabling VC, did-insert got triggered only after the full table load
		// But, after enabling VC, did-insert is getting triggered with just table-header row ready, and nothing in body
		// so introducing some delay for the table body to get ready
		run.later(() => {

			const tableOptionsEl = document.querySelector('.ember-table-wrapper .table-options');
			const filterToggleEl = document.querySelector('#view-query-form-trigger');

			const additionalTopSpacing = this.args.additionalTopSpacing || 0;

			hookDynamicBannerBasedCalc([
				{ el: tableOptionsEl, additionalTopSpacing }, 
				{ el: filterToggleEl, additionalTopSpacing }
			]);

			const isBrowserCompatible = isDragDropFreezeCompatible();

			if (!isBrowserCompatible) {
				let columns = document.querySelectorAll('.is-fixed-left');
				columns.forEach(column => {
					column.classList.add('disable-fixed-column');
				});
			}

			if (this.enableDragDropFreezeColumns) {
				this.tableEl = tableEl;
				this.initDragDropFreezeColumns();
			}
		}, 250);

		this.args?.onTableInsert?.();
	}

	@action onTableHeadersUpdated(tableEl /*updatedHeaders*/) {
		this.tableEl = tableEl;
		run.next(() => {
			this.setupFixedColumnsDragHandleEvents();
		});
	}

	// `this.args.columns` also has the new width updated in it
	@action onHeaderColumnResizeEnd(resizedColumn) {
		this.resizingColumn = {};
		this.args.onHeaderColumnResize?.(resizedColumn);

		run.next(() => {
			this.setupFixedColumnsDragHandleEvents();
		});
	}

	// did-update hook
	@action onDataUpdated() {
		this.selectedIndex = 0;
		this.selectRows([]); // reset selection on every data reload

		this.setSelectedRows();

		if (this.hasSortableTableHeader) {
			this.sortedColumns = [{
				valuePath: this.getColumnData('sortKey', this.args.sortBy)?.valuePath,
				isAscending: isEqual(this.args.sortDirection, DIR_ASCENDING),
			}];
		}

		run.next(() => {
			this.setupFixedColumnsDragHandleEvents();
		});
	}

	// did-update hook: Used to reset selection in case of bulk actions callback
	@action checkResetSelection(el, [resetSelection]) {
		if (resetSelection) {
			this.selectedIndex = 0;
			this.selectedRows = A([]);
		}
	}

	// Extra classes that gets added to table row, based on conditions, if any
	@action getRowClasses({ rowValue: currentRow }) {
		let rowClassNames = '';

		const currentIndex = this.args.rows?.findIndex?.((row) => row.id === currentRow.id) || 0;
		const isCurrentRow = (currentIndex === this.selectedIndex);

		if (this.isKeyboardShortcutsEnabled && isCurrentRow) {
			rowClassNames = 'highlight-marker';
		}

		const attrValueCheck = ({ attr, values }) => values.includes(+currentRow[attr] || currentRow[attr]);
		const canGreyOut = this.rowGreyOutConditions.length && this.rowGreyOutConditions.every(attrValueCheck);

		if (canGreyOut) {
			rowClassNames += ' greyed-out';
		}

		const isBold = this.rowBoldConditions.length && this.rowBoldConditions.every(({ attr, values }) => values.includes(currentRow[attr]));
		if(!canGreyOut && isBold) {
			rowClassNames += ' is-bold';
		}

		if(currentRow.rowClass) {
			rowClassNames += ` ${currentRow.rowClass}`;
		}

		return rowClassNames;
	}

	@action onRowSelect(selectedRow, e) {
		if(selectedRow.canSelect !== false) {
			selectedRow.isChecked = e?.target?.checked;
			this.selectRows(selectedRow);
		}
		else {
			this.selectRows(this.selectedRows);
		}
	}

	// Common handler for all types of sorts
	@action onSort(sorted) {
		let sortKey, isAscending;

		if (this.hasSortableTableHeader) {
			if (sorted.length > 1) {
				// multi-column sort not supported
				this.sortedColumns = [sorted[0]];
			} else {
				let hasExistingSort = this.sortedColumns && this.sortedColumns.length;
				let isDefaultSort = !sorted.length;

				if (hasExistingSort && isDefaultSort) {
					// override empty sorts with reversed previous sort
					let newSorts = [
						{
							valuePath: this.sortedColumns[0].valuePath,
							isAscending: !this.sortedColumns[0].isAscending,
						},
					];
					this.sortedColumns = newSorts;
				} else {
					this.sortedColumns = sorted;
				}
			}

			const sortingColumn = this.sortedColumns[0];
			sortKey = this.getColumnData('valuePath', sortingColumn.valuePath).sortKey;
			isAscending = sortingColumn.isAscending;
		} else if (this.sortType === 'dropdown') {
			sortKey = sorted[0].sortKey;
			isAscending = sorted[0].isAscending;
		}

		this.args.sortPaginate?.({
			page: this.args.page, // retain existing page number on sort
			dir: isAscending ? DIR_ASCENDING : DIR_DESCENDING,
			sortBy: sortKey,
		});
	}

	@action toggleSelectAll() {
		const isAllSelected = this.isAllSelected;
		const isAnySelected = this.args.hasSelection;
		const canSelectAll = !isAnySelected && !isAllSelected;

		if (canSelectAll) {
			let selectedTableRows = [...this.args.rows].filter(row => row.canSelect !== false).map((row) => {
				row.isChecked = true;
				return row;
			});
			this.selectRows(selectedTableRows);
		} else {
			this.args.rows.forEach((row) => (row.isChecked = false));
			this.selectRows(A([]));
		}
	}

	@action setPageNav(page) {
		this.invokePageNav(page);
	}

	@action setPerPageNav(pageSize) {
		this.selectedRows = A([]);
		this.currentUser.perPageCount = pageSize; // set the per_page_count in current_user service
		this.args.setPerPageNav?.({ pageSize });
		window.scrollTo(0, 0);

		// set the user preference for per_page_count
		this.fetch.request(`agents/${this.currentUser.userId}/entity-per-page`, {
			method: 'PUT',
			body: { per_page_count: pageSize },
		});
	}

	@action exportButtonAction() {
		this.args.exportButtonAction?.();
	}

	@action importButtonAction() {
		this.args.importButtonAction?.();
	}

	@action onHeaderColumnResizing(resizingColumn) {
		this.resizingColumn = resizingColumn;
		this.args.onHeaderColumnResizing?.(resizingColumn);
	}

	// Infinite pagination logic can be triggered from here
	@action onLastReached() {
		this.args.onLastReached?.();
	}

	@action onRowClicked(currentEntityRow, event) {
		this.args.rowClickCallback?.(currentEntityRow, event);
	}

	/**
	 * Keyboard shortcuts handler methods
	 */

	// prev page via top mini pagination
	@action
	prevPage() {
		this.args?.shortcutsHandler(null, { action: 'prev' });
	}

	// next page via top mini pagination
	@action
	nextPage() {
		this.args?.shortcutsHandler(null, { action: 'next' });
	}

	// highlight prev row
	@action
	prevRow() {
		this.selectedIndex > 0 ? --this.selectedIndex : 0;
		this.args?.shortcutsHandler(this.args?.rows[this.selectedIndex], {
			action: 'highlight',
		});
	}

	// highlight next row
	@action
	nextRow() {
		this.selectedIndex === this.args?.rows.length - 1
			? this.selectedIndex
			: ++this.selectedIndex;
		this.args?.shortcutsHandler(this.args?.rows[this.selectedIndex], {
			action: 'highlight',
		});
	}

	// view current row
	@action
	viewActiveRow() {
		this.args?.shortcutsHandler(this.args?.rows[this.selectedIndex], {
			action: 'enter',
		});
	}

	// select current row
	@action
	selectARow() {
		let selectedRow = this.args.rows[this.selectedIndex];
		selectedRow.isChecked = !selectedRow.isChecked;

		this.selectRows(selectedRow);
		this.args?.shortcutsHandler(this.selectedRows);
	}

	// select all rows
	@action
	selectAllRow() {
		this.toggleSelectAll();
		this.args?.shortcutsHandler(this.selectedRows);
	}

	@action
	viewPreferenceCallback(type) {
		this.viewPreference = type;
	}

	@action
	onColumnCustomizerOpen() {
		this.args.onColumnCustomizerOpen?.();
		run.next(() => {
			document.querySelector('#go-to-view-preference')?.focus();
		});
	}

	@action
	onColumnCustomizerClose(dropdown, event) {
		// Handled event check for on outside click dropdown to not close
		if(event && !event?.srcElement?.classList?.contains('column-customizer-btn')) {
			return false;
		}

		this.args.onColumnCustomizerClose?.();

		// reset with current user view preference or default view
		this.viewPreferenceCallback(this.currentUser.getPreferredTableView(underscore(this.config.module)));
		return true;
	}

	willDestroy() {
		super.willDestroy(...arguments);

		this.tableShortcutsService.disable();
		this.args.onTableDestroy?.();
		window.removeEventListener('table-adjust', this.tableAdjustHandler);

		// tableEl is null when switching from view having no entities to view having entities
		if (this.enableDragDropFreezeColumns && this.tableEl) {
			let dragHandles = this.tableEl.querySelectorAll('[class*="drag_handle_"]');
			dragHandles.forEach((dragHandle) => {
				dragHandle.removeEventListener('mousedown', this.mouseDownHandler);
			});
		}
	}
}
