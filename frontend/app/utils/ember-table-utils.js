import { camelize } from '@ember/string';
import { isPresent } from '@ember/utils';
import { set } from '@ember/object';
import { isArray } from '@ember/array';
import { run } from '@ember/runloop';
import BrowserUtils from 'freshservice/utils/browser-utils';
import unEscapeSpecialChars from 'freshservice/utils/unescape-special-chars';

const getClassName = (header) =>
	'cell_' + (header.field_type || 'default_' + header.name);

const getCellComponent = (header, TABLE_CONFIG) => {
	const key = header.field_type || header.name;
	return (
		TABLE_CONFIG.CELL_COMPONENTS_MAP[key] || TABLE_CONFIG.DEFAULT_CELL_COMPONENT
	);
};

/**
 * @function getValuePath
 * @param {String} key: Header key
 * @param {boolean} camelizeNestedValue: Whether to camelize nested value or not(default: false)
 * 																		: Used for nested fields declared in the model
 * 																		: Ex: ticket -> requester -> locationName
 * @returns : Camel case version of the given key. Supports nested keys also.
 * @example: 'display_id' --> 'displayId'
 * @example: 'custom_fields.custom_text_field' --> 'customFields.custom_text_field'
 * @example: camelizeNestedValue = true => 'requester.location_name' --> 'requester.locationName'
 * @example: camelizeNestedValue = true => 'status_page.custom_domain' --> 'statusPage.customDomain'
 */
const getValuePath = (key, camelizeNestedValue = false) =>
	key
		.split('.')
		.map((str, i) => (camelizeNestedValue ? camelize(str) : (i === 0 ? camelize(str) : str)))
		.join('.');

const getWidth = (header, TABLE_CONFIG, moduleService) => {
	const key = header.field_type || header.name;
	const savedWidthPref = moduleService?.tableColumnWidthPref || {};
	const savedWidthPrefValue = savedWidthPref && savedWidthPref[header.name];

	return (
		savedWidthPrefValue ||
		TABLE_CONFIG.TABLE_COLUMN_WIDTHS[key] ||
		TABLE_CONFIG.DEFAULT_COLUMN_WIDTH
	);
};

const getMinWidth = (header, TABLE_CONFIG) => {
	return (TABLE_CONFIG.TABLE_COLUMN_MIN_WIDTHS
		 && TABLE_CONFIG.TABLE_COLUMN_MIN_WIDTHS[header.field_type || header.name])
}

const getValuePathForConfig = (header, TABLE_CONFIG) => {
	if(TABLE_CONFIG.PRESERVE_VALUE_PATH) {
		return header.key;
	}
	return getValuePath(header.key || '', TABLE_CONFIG.CAMELIZE_NESTED_VALUE_IN_HEADER_FOR?.includes(header.name));
}

const getHeaderLabel = (TABLE_CONFIG, label = '') => {
	if (TABLE_CONFIG.UNESCAPE_HEADER_LABEL) {
		return unEscapeSpecialChars(label);
	}
	return label;
}

const getHeaderCellComponent = (header, TABLE_CONFIG) => {
	return TABLE_CONFIG.HEADER_CELL_COMPONENTS_MAP?.[header?.name] || null;
}

/**
 * @function buildHeaderConfig
 * @description Returns config for a single header
 * @param {Object[]} header
 * @param {Object} TABLE_CONFIG
 * @param {Service} moduleService
 * @returns {Object} column config
 */
const buildHeaderConfig = (header, TABLE_CONFIG, moduleService) => {

	let config = {
		name: header.name,
		valuePath: getValuePathForConfig(header, TABLE_CONFIG),
		label: getHeaderLabel(TABLE_CONFIG, header.label),
		position: header.position,
		nested: header.nested,
		hidden: !header.selected,
		isResizable: true,
		isSortable: header.isSortable || false,
		sortKey: header.sortKey || header.key,
		width: getWidth(header, TABLE_CONFIG, moduleService),
		minWidth: getMinWidth(header, TABLE_CONFIG) || TABLE_CONFIG.DEFAULT_COLUMN_MIN_WIDTH,
		cellComponent: getCellComponent(header, TABLE_CONFIG),
		headerCellClassNames: `${getClassName(header)}_header`,
		cellClassNames: `${getClassName(header)}_item`,
		htmlFormatting: header.field_type === 'custom_url' || header.htmlFormatting,
		headerCellComponent: getHeaderCellComponent(header, TABLE_CONFIG)
	};

	if (header.field_type === 'custom_date') {
		config.dateOnly = header.date_only;
	}

	if (header.frozen) {
		config.isFixed = 'left';
		config.isResizable = false;
	}

	return config;
};

/**
 * General table utils
 * @private
 * @param {[{}]} headers
 * @returns - { availableWidth, allColsWidthSum, allFixedCols, isAllColsFixed, lastFixedColIndex, lastFixedCol }
 */
const utils = (headers) => {
	const tableContainer = document.querySelector('.ember-table-wrap');
	const getSumByWidth = (arr, by = 'width') => {
		return arr.reduce((sum, obj) => ((sum += obj[by]) && sum), 0);
	};
	const fixedCols = headers.filter((h) => h.isFixed === 'left');
	const lastFixedColIndex = fixedCols.length - 1;

	return {
		availableWidth: tableContainer?.offsetWidth || 0,
		allColsWidthSum: getSumByWidth(headers),
		allFixedCols : headers.filter(h => h.isFixed),
		isAllColsFixed: headers.every(h => h.isFixed),
		lastFixedColIndex,
		lastFixedCol: fixedCols[lastFixedColIndex]
	}
}

/**
 * Viewport related util
 * @public
 * @param {[{}]} headers
 * @returns - { viewportBoundMaxIndex, viewportBoundMaxSum, isAllColsInViewportFixed }
 */
const columnsInViewport = (headers) => {
	let { availableWidth, allFixedCols } = utils(headers);
	let index = -1, sum = 0;

	// The purpose of `[].find()` is only to
	// break out of the loop on one particular condition, with certain values retained as such.
	allFixedCols.find((header, i) => {
		const isNotOverflowing = (sum + header.width) < availableWidth;

		if (isNotOverflowing) {
			sum += header.width;
			index = i;

			!header.cellClassNames.includes('in-view') &&
				set(header, 'cellClassNames', header.cellClassNames + ' in-view');
			!header.headerCellClassNames.includes('in-view') &&
				set(header, 'headerCellClassNames', header.headerCellClassNames + ' in-view');
		}

		return !isNotOverflowing;
	});

	return {
		viewportBoundMaxIndex: index,
		viewportBoundMaxSum: sum,
		isAllColsInViewportFixed: !!headers[index + 1]?.isFixed,
	}
}

/**
 * @function calibrateWidths
 * @private
 * @description
 * 	Perform width adjustments for the fixed columns, if
 * 		-> ALL COLUMNS ARE FIXED	and
 * 		-> DON'T SUM UP TO FIT or EXCEEDS the available width in the view port
 * 	In all other cases, width adjustment happens automatically the table add-on.
 * @param {Object[]} headers
 * @param {Boolean} isDragDropFreezeColsEnabled
 */
const calibrateWidths = (headers, FIXED_COLS_DRAG_HANDLE_COLUMN) => {
	const isDragDropFreezeColsEnabled = !FIXED_COLS_DRAG_HANDLE_COLUMN.hidden;

	let { isAllColsFixed, allColsWidthSum, availableWidth } = utils(headers);

	/**
	 * 1. Auto fixer : Auto adjust last column in viewport & place drag-handle at viewport end,
	 * if fixed cols width sum EXCEEDS / OVER FIT IN THE VIEWPORT
	 */
	let dragHandle;
	let dragHandleIndex;

	if (isDragDropFreezeColsEnabled) {
		dragHandleIndex = headers.map(h => h.name).indexOf('dragHandle');

		if (dragHandleIndex > 0) {
			dragHandle = headers.splice(dragHandleIndex, 1)[0];
		}
	}

	let {
		viewportBoundMaxIndex: index,
		viewportBoundMaxSum: sum,
		isAllColsInViewportFixed
	} = columnsInViewport(headers);
	// Some case the `tableHeadersBuilder` called before <section '.ember-table-wrap' ..> renders
	if (isAllColsInViewportFixed) {
		index = index === -1 ? (dragHandleIndex-1) : index;
		if (isDragDropFreezeColsEnabled) {

			// Adjust width of the last viewport-visible fixed column
			if (headers[index]) {
				set(headers[index], 'width', headers[index].width + availableWidth - sum - dragHandle?.width);
			}

			// Insert drag-handle column as the last column in the view port
			dragHandle.position = index + 1;
			headers.splice(index + 1, 0, dragHandle);
		} else {

			// Adjust width of the last viewport-visible fixed column
			if (headers[index]) {
				set(headers[index], 'width', headers[index].width + availableWidth - sum);
			}
		}
	} else {
		if (isDragDropFreezeColsEnabled && dragHandleIndex > 0) {
			headers.splice(dragHandleIndex, 0, dragHandle);
		}
	}

	/**
	 * 2. Proportionate splitter : Proportionately inc. existing col. widths based on the remaining width,
	 * incase ALL columns are FIXED and DOESN'T FIT / UNDER FIT IN THE VIEWPORT
	 */
	if (isAllColsFixed) {
		if (allColsWidthSum < availableWidth) {

			let isCheckBoxColumn = headers[0].name === 'isSelected';
			let isDragHandleColumn = isDragDropFreezeColsEnabled && headers[headers.length - 1].name === 'dragHandle';
			let columnsCount = headers.length -
				(isDragHandleColumn
					? (isCheckBoxColumn ? 2 : 1)
					: (isCheckBoxColumn ? 1 : 0)
				);
			let remainingWidth = (availableWidth - allColsWidthSum);
			remainingWidth = remainingWidth - (isDragHandleColumn ? 2 : 0); // 2px

			headers.forEach((h) => {
				if (!['isSelected', 'dragHandle'].includes(h.name)) {
					h.width += remainingWidth / columnsCount; 									// proportional increment
				}
			});
		}
	}
};

/**
 * @function postProcessColumns
 * @description Insert drag-handle column if drag-drop freeze column interaction is enabled or set classes accordingly for separator line shadows
 * @param {Object[]} headers
 * @param {Object} FIXED_COLS_DRAG_HANDLE_COLUMN
 */
const postProcessColumns = (headers, FIXED_COLS_DRAG_HANDLE_COLUMN) => {
	const { lastFixedColIndex, lastFixedCol } = utils(headers);

	if (lastFixedCol) {
		const isBrowserCompatible = isDragDropFreezeCompatible();
		const isDragDropFreezeColsEnabled =  isBrowserCompatible && !FIXED_COLS_DRAG_HANDLE_COLUMN.hidden;

		if (isDragDropFreezeColsEnabled) {
			/**
			 * Insert the new drag-handle column after the last fixed column
			 */
			FIXED_COLS_DRAG_HANDLE_COLUMN.position = lastFixedCol.position;
			headers.splice(lastFixedColIndex + 1, 0, FIXED_COLS_DRAG_HANDLE_COLUMN);
		} else {
			/**
			 * Skip inserting the drag-handle column
			 * and set up right border only on the last (right-most) fixed column
			*/
			const appendClass = (col, attr, cls) =>
				!col[attr].includes(` ${cls}`) && (set(col, attr, (col[attr] + ` ${cls}`)));

			appendClass(lastFixedCol, 'headerCellClassNames', 'last');
			appendClass(lastFixedCol, 'cellClassNames', 'last');
		}
	}
};

/**
 * @function buildConfigs
 * @description Constructs column configs for all eligible columns
 * @param {Object[]} headers
 * @param {Object} TABLE_CONFIG
 * @param {Object} CHECKBOX_COLUMN
 * @param {Service} moduleService
 * @returns Column configs
 */
const buildConfigs = (headers, TABLE_CONFIG, CHECKBOX_COLUMN, moduleService) => {
	let configs = [];

	const buildHeader = (header) =>	buildHeaderConfig(header, TABLE_CONFIG, moduleService);

	const byPosition = (h1, h2) => h1.position - h2.position;

	// Extraction seq: Flatten --> Filter --> Map --> Unshift --> Sort
	const flatHeaders = headers.reduce(_flatten, []);
	const selectedHeaders = flatHeaders.filter((h) => h.selected && h.position);
	const mappedSelectedHeaders = selectedHeaders.map(buildHeader);
	CHECKBOX_COLUMN && mappedSelectedHeaders.unshift(CHECKBOX_COLUMN); // Insert checkbox column as first column
	configs = mappedSelectedHeaders.sort(byPosition);

	return configs;
}

// Flatten nested fields with missing attrs copied from parent
const _flatten = (res, header) => {
	res.push(header);

	if (isPresent(header.nested)) {
		let nestedArr = header.nested.map((n) => {
			let { field_type, fixed } = header;
			n.isSortable = n.is_sortable;
			n.sortKey = n.sort_key;
			return { ...n, field_type, fixed };
		});

		res.push(...nestedArr);
	}

	return res;
};

/**
 * @function buildTableHeaders
 * @public
 * @param {Object[]} headers - Table headers data
 * @param {Object} tableConfig - Table config constant (default cell widths, default cell width, cell components map, etc.)
 * @param {Object[]} checkboxColumn - Checkbox column config to be inserted at first position, can be passed in based on priv checks
 * @param {Object} service - Service that contains `tableColumnWidthPref` getter field to get browser persisted table widths
 * @returns {Object[]} columnHeaders - column config of the table
 */
const tableHeadersBuilder = ({
	headers,
	tableConfig: TABLE_CONFIG,
	checkboxColumn: CHECKBOX_COLUMN,
	fixedColsDragHandleColumn: FIXED_COLS_DRAG_HANDLE_COLUMN,
	service: moduleService
}) => {
	let columnsConfig = [];

	if (isPresent(headers)) {

		// Step 1. Build configs for all eligible columns
		columnsConfig = buildConfigs(headers, TABLE_CONFIG, CHECKBOX_COLUMN, moduleService);

		// Step 2. Insert drag-handle column or set class names
		postProcessColumns(columnsConfig, FIXED_COLS_DRAG_HANDLE_COLUMN);

		// Step 3. Adjust width if under-fitting or over-fitting
		calibrateWidths(columnsConfig, FIXED_COLS_DRAG_HANDLE_COLUMN);
	}

	return columnsConfig;
};

/**
 * @function buildTableHeaders
 * @public
 * @param {Object[]} headers - Table headers data
 * @param {Object} tableConfig - Table config constant (CAMELIZE_NESTED_VALUE_IN_HEADER_FOR etc.)
 */
const sortableColumnsArrayBuilder = ({
	headers,
	tableConfig: TABLE_CONFIG
}) => {
	let sortableColumnsConfig = [];

	if (isPresent(headers)) {
		// Extraction seq: Flatten --> Filter --> Map
		const buildHeader = (header) =>	_buildSortableHeaderConfig(header, TABLE_CONFIG);
		const flattenedHeaders = headers.reduce(_flatten, []);
		const sortableHeaders = flattenedHeaders.filter((h) => h.isSortable);
		sortableColumnsConfig = sortableHeaders.map(buildHeader);
	}

	return sortableColumnsConfig;
}

/**
 * @function _buildSortableHeaderConfig
 * @description Constructs column configs for a sortable column with sort related data
 * @param {Object[]} header
 * @param {Object} TABLE_CONFIG
 * @returns Sortable Column config
 */
const _buildSortableHeaderConfig = (header, TABLE_CONFIG) => {
	return {
		name: header.name,
		valuePath: getValuePathForConfig(header, TABLE_CONFIG),
		label: getHeaderLabel(TABLE_CONFIG, header.label),
		isSortable: header.isSortable || false,
		sortKey: header.sortKey || header.key
	};
};

/**
 * @public
 */
const updateHeaderModel = (store, moduleName, headers, positions, frozenCols) => {
	const columnsKeys = Object.keys(positions);
	const headersModel = headers.map((header) => {
		let headerJSON = header.toJSON?.() || header;

		headerJSON.id = headerJSON.name;
		headerJSON.selected = columnsKeys.includes(headerJSON.name);
		headerJSON.frozen = frozenCols.includes(headerJSON.name);
		headerJSON.nested && header.nested.forEach((nestedHeader) => (nestedHeader.frozen = frozenCols.includes(nestedHeader.name)));
		headerJSON.nested && header.nested.forEach((nestedHeader) => (nestedHeader.isSortable = (nestedHeader.is_sortable || headerJSON.isSortable)));
		headerJSON.position = positions[headerJSON.name] || headerJSON.position;
		headerJSON.isSortable = headerJSON.is_sortable || headerJSON.isSortable;

		return headerJSON;
	});

	run(() => {
		store.unloadAll(`${moduleName}-table-header`);
	});

	return headersModel.map(h => store.createRecord(`${moduleName}-table-header`, h));
}

const isDragDropFreezeCompatible = () => {
	const browser = BrowserUtils.getBrowserInfo();
		// disable freeze columns for RTL Safari Version 14
		const emberRootEle = document.getElementById('ember-body-content')
		const direction = emberRootEle?.getAttribute('dir') || document.dir;
		return !( direction === 'rtl' && browser.name === 'Safari' && browser.version === '14');
}

const extractHeaderIncludes = (headers, defaultIncludes = []) => {

	// Collect 'include' param including nested fields
	const reducer = (res, header) => {
		const _include = header.include;
		if (_include) {
			isArray(_include) ? res.push(..._include) : res.push(_include);
		}
		header.nested && res.push(...header.nested.reduce(reducer, []));
		return res;
	};

	const getIncludes = (headers) => {
		const extractedIncludes = headers.reduce(reducer, [...defaultIncludes]);	// shallow copy
		return [...new Set(extractedIncludes)].join(','); 												// without duplicates
	};

	if (headers) {
		const selectedHeaders = headers.filter((h) => h.selected);

		return getIncludes(selectedHeaders);
	}
}

/**
 * To be used only when the headers are dynamic and needs to be fetched via a separate endpoint like `/headers`
 * and the response data needs some formatting to match what ember-table addon needs.
 *
 * For static headers, a single simple constant would do (but needs explicit width adjustments like in `calibrateWidths`)
 */
export {
	tableHeadersBuilder,
	columnsInViewport,
	updateHeaderModel,
	isDragDropFreezeCompatible,
	extractHeaderIncludes,
	sortableColumnsArrayBuilder
};
