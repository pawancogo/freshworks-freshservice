import { A } from '@ember/array';
import { copy } from 'ember-copy';
import window from 'ember-window-mock';
import { camelize } from '@ember/string';
import { pluralize } from 'ember-inflector';
import { isPresent, isEmpty } from '@ember/utils';

import { CLASS_NAMES } from 'freshservice/utils/accordion-dom';
import { HTTP_STATUS_CODES } from 'freshservice/constants/http-status-codes';
import { EMAIL_VALIDATION_REGEX } from 'freshservice/constants/app-constants';
import ENV from 'freshservice/config/environment';
import { LANGUAGES } from 'freshservice/constants/common/languages';

const SIDEBAR_WIDTH = 300;
/**
 * Converts the given dasherized or underscored cased string to camelcase
 * @example 'foo-bar' --> 'fooBar'
 * @example 'foo_bar' --> 'fooBar'
 * @param str [String]
 * @returns {*} [String]
 */
const snakeCaseToCamelCase = (str) => (str && str.replace(
	/([-_][a-z])/g,
	(group) => group.toUpperCase()
		.replace('-', '')
		.replace('_', '')
));

/**
* Converts the given camelCase to underscored cased string
* @example 'fooBar' → 'foo_bar'
* @param str (String)
* @returns String
*/
const camelCaseToSnakeCase = str => str.replace(/[A-Z]/g, letter => `_${letter.toLowerCase()}`);

const jsonStringify = (window.ItilUtil && window.ItilUtil.jsonStringifyWrapper) || JSON.stringify;

// Cannot be used if the object includes date attributes
const deepCloneNestedObject = (object) => {
	try {
		// Possible performance impact for large objects. Please use at your own discretion.
		return JSON.parse(jsonStringify(object));
	} catch (e) {
		return {};
	}
};

const deepCloneNestedObjectWithFunctions = (obj) => {
	if (obj === null || typeof obj !== 'object') {
		// Return the value if obj is not an object
		return obj;
	  }

	  // Handle Arrays
	  if (Array.isArray(obj)) {
		const arrCopy = [];
		obj.forEach((item, index) => {
		  arrCopy[index] = deepCloneNestedObjectWithFunctions(item);
		});
		return arrCopy;
	  }

	  // Handle Objects
	  const objCopy = {};
	  Object.keys(obj).forEach((key) => {
		objCopy[key] = deepCloneNestedObjectWithFunctions(obj[key]);
	  });
	  return objCopy;
}

// Return the file extension
const getFileExtension = (fileName) => {
	var extSplit = fileName.split('.');
	/**
	 * Here the different case for file extension
	 * extSplit.length === 1 -> File without extension - Ex: Dockerfile, Gemfile, LICENSE
	 * (extSplit[0] === "" && extSplit.length === 2) -> Hidden files - Ex: .env, .husky, .gitignore
	 * extSplit[extSplit.length-1] === "" -> File name ends with '.' - Ex: `sample.`, `any.`
	 */

	if(extSplit.length === 1 || (extSplit[0] === "" && extSplit.length === 2) || extSplit[extSplit.length-1] === "") {
		return "";
	}
	else {
		return ('.' + extSplit.pop().toLowerCase());
	}
};

// ember util isEmpty({}) => false, which is wrong
// https://github.com/emberjs/ember.js/issues/5543
const isObjectEmpty = (obj = {}) => {
	if(obj === null || obj === undefined) return true;
	return Object.keys(obj).length === 0;
}

const convertChoiceIdToString = (field) => {
	let fields = copy(field.choices, true);
	fields.forEach((choice) => {
		choice.id = choice.id.toString();
	});
	return fields;
}

const isObject = (object) => {
	return object && typeof object === 'object' && !Array.isArray(object);
}

// Deep merge object2 into object1
const deepMergeObject = (target, source) => {
	if (isObject(target) && isObject(source)) {
		Object.keys(source).forEach(key => {
			if (isObject(source[key]) && key in target) {
				deepMergeObject(target[key], source[key]);
			}
			else {
				Object.assign(target, { [key] : source[key]});
			}
		});
	}
};

const isJsonValid = (json) => {
	try {
		if (typeof json === 'string') {
			JSON.parse(json);
			return true;
		}
		return true;
	} catch (e) {
		return false;
	}
};

const safeJsonParse = (json) => {
	if (typeof json === 'string') {
		try {
			return JSON.parse(json);
		} catch (e) {
			return null;
		}
	}
}

/**
 * Inverts key-value pair in a flat object.
 * Nested objects are not supported.
 *
 * @param {Object} obj - Flat object to be inverted
 * @returns Inverted object
 * @example `{a: 1, b: 2}` --> `{1: a, 2: b}`
 */
const invertObject = (obj) =>
	Object.assign({}, ...Object.entries(obj).map(([a, b]) => ({ [b]: a })));

/**
 * Adds padding of 0 for single digit hour and minute in Time.
 *
 * @param {String} number
 * @param {Number} amount
 * @returns String
 * @example `{number: '2', amount: 2}` --> `02`
 */
const pad = (number, amount = 2) => {
	if(number.length < amount) {
		let padding = new Array(amount).fill('0').join('');
		return `${padding}${number}`.slice(-amount);
	}
	return number;
}

/**
 * @method regExpMatchAll
 * @param {String} inputString
 * @param {RegExp} regExp - with 'g' flag
 *
 * @description
 *  - Contains polyfill for `String.prototype.matchAll` for IE 11 support
 *  - Uses `String.prototype.matchAll` for all non IE browsers
 */
const regExpMatchAll = (inputString, regExp) => {
	let matches = [];

	if (String.prototype.matchAll) {
		matches = [...inputString.matchAll(regExp)];
	} else {	// IE specific fix

		if (!regExp.global) {
			throw new TypeError("Flag /g must be set!");
		}

		let match = null;
		while ((match = regExp.exec(inputString)) !== null) {
			matches.push(match);
		}
	}

	return matches;
};

/**
 *
 * @param {String} string
 * @description
 * - Checks whether the given regular expression is valid or not.
 */
 const validateRegex = (string) => {
    let isValid = true;
    try {
        new RegExp(string);
    } catch(e) {
        isValid = false;
    }
    return isValid;
}

/**
 * Wrapper for 'window.open'
 *
 * @param moduleName: String
 * @param id: Number
 * @param openInNewTab: Boolean
 * @param appendQuery: string //ex: 'per_page=1&page=1'
 * @returns {Promise<void>}
 */
const openUrl = (moduleName, id, openInNewTab = false, appendHash, appendQuery) => {
	if (!moduleName) {
		return Promise.reject();
	}

	let url = null;
	let path = MODULE_URLS[moduleName] || moduleName;
	let hash = null;

	if (path) {
		hash = (path.indexOf('#') > -1) ? path : null;    // given path is hash ?
		if (hash) {
			url = null;
		} else {
			const withoutMiddleSeparator =  (host, path) => host+path;
			const withMiddleSeparator = (host, path) => host+'/'+path;
			const addOrigin = (path, template) => path.indexOf(window.location.origin) == -1
			? template(window.location.origin, path)
			: path;
			const isAbsoluteUrl = path => path.startsWith('/');

			path = id ? `${path}/${id}` : `${path}`;        // index or show ?
			url = isAbsoluteUrl(path)
				? addOrigin(path, withoutMiddleSeparator)
				: addOrigin(path, withMiddleSeparator);

			url = appendHash? `${url}#${appendHash}` : url;
			url = appendQuery? `${url}?${appendQuery}` : url;
		}
	} else {
		url = `${window.location.origin}`;
	}

	// To be replaced with 'transitionToRoute' later.
	if (url) {
		openInNewTab
			? window.open(url, "_blank", "noreferrer,noopener") 	// new tab
			: (window.location.href = url);												// same tab without affecting history
	} else if (hash) {
		window.location.hash = hash;
	}

	return Promise.resolve();
};

const nativeFormSubmit = (url = '', method = 'POST', formData = {}) => {
  if(url.trim() === '') return;

  var formElement = document.createElement('form');
  formElement.setAttribute('action', url);
  formElement.setAttribute('method', method);
  formElement.classList.add('hide');

  for(let key in formData) {
    if(Object.hasOwnProperty.call(formData, key)) {
      const inputElem = document.createElement('input');
      inputElem.setAttribute('type', 'hidden');
      inputElem.setAttribute('name', key);
      inputElem.setAttribute('value', formData[key]);
      formElement.appendChild(inputElem);
    }
  }

  document.body.appendChild(formElement);
  formElement.submit();
}

/**
 *
 * @param {String} link
 * @param {String} classNames
 * @param {Boolean} isExternal
 * @returns {String}
 *
 * @description Constructs the anchor tag information for providing in translation.
 */
const getAttrForLink = (link, classNames='', isExternal=false) => {
	return `class="${classNames}" href="${link}" ${(isExternal ? 'target="_blank" rel="noreferer noopener"' : '')}`;
}

// To be used for legacy url to load via pjax
const openUrlInPjax = (url, container="#body-container") => {
	window.jQuery?.pjax?.({ url, container, timeout: -1 });
}

/**
 * Round off the value of 1000 to 1k
 **/
const roundOffToK = (value) => {
	return Math.abs(value) > 999
		? Math.sign(value) * ((Math.abs(value) / 1000).toFixed(1)) + 'k'
		: Math.sign(value) * Math.abs(value)
}

const EMBER_MODULE_URLS = {
	'tickets': 'a/tickets',
	'problems': 'a/problems',
	'changes': 'a/changes',
	'releases': 'a/releases',
	'dashboard': 'a/dashboard',
	'marketplace_gallery': 'a/admin/marketplace/gallery'
}

const MODULE_URLS = {
	'dashboard'        : 'helpdesk/dashboard',
	'contracts'        : 'cmdb/contracts',
	'assets'           : 'cmdb/items',
	'requesters'       : 'itil/requesters',
	'departments'      : 'itil/departments',
	'agents'		   : 'agents',
	'tickets'          : 'a/tickets',
	'new_ticket'       : 'a/tickets/new',
	'admin_home'       : 'admin/home',
	'subscription'     : 'subscription',
	'scan_agents_ui'   : 'itil/scan_agents_ui',
	'vendors'          : 'itil/vendors',
	'users'            : 'users',
	'support_channels' : 'admin/support_channels',
	'email_configs'    : 'admin/email_configs',
	'service_request'  : 'catalog/request_items',
	'roles'            : 'admin/roles',
	'new_role'	       : 'admin/roles/new',
	'new_problem'		   : 'a/problems/new',
	'problems'			   : 'a/problems',
	'changes'			     : 'a/changes',
	'new_change'		   : 'a/changes/new',
	'releases'			   : 'a/releases',
	'new_release'		   : 'a/releases/new',
	'saas_management'  : 'admin/saas_management',
	'day_pass': 'admin/day_passes',
	'journey-request'	 : 'a/journeys/requests',
};

const EMPLOYEE_JOURNEY_MODULES = [
	'onboarding-requests',
	'offboarding-requests'
];

const ARRAY_UTILS = {

	// unique union : arr1=[1,2,3], arr2=[2,3,4] yields [1,2,3,4]
	union: (arr1, arr2) => [...new Set([...arr1, ...arr2])],

	// arr1=[1,2,3], arr2=[2,3,4] yields [2,3]
	intersection: (arr1, arr2) => arr1.filter(x => arr2.includes(x)),

	// arr1=[1,2,3], arr2=[2,3,4] yields [1]
	difference: (arr1, arr2) => arr1.filter((x) => !arr2.includes(x)),

	// arr1=[1,2,3], arr2=[2,3,4] yields [1,4]
	symmetricDifference: (arr1, arr2) =>
		arr1.filter((x) => !arr2.includes(x)).concat(arr2.filter((x) => !arr1.includes(x)))
};

// TODO: move all object utils code inside this wrapper
const OBJECT_UTILS = {
	isObject,
	invertObject,
	isObjectEmpty,
	deepMergeObject
};

const JSON_UTILS = {
	isJsonValid,
	safeJsonParse,
	jsonStringify
};

const StringUtils = {
	isString: (value) => (value && typeof value === 'string')
};

const unescapeHtml = (escapedStr) => {
	const div = document.createElement('div');
	div.innerHTML = escapedStr;
	const child = div.childNodes[0];
	return child ? child.nodeValue : '';
};


// ---------- Dynamic top banner handling related ----------

let bannerObserverEls = new Set(); // persists all elements that are interested in banner loading event

/**
 * bannerObserverEls.add(
 * 	{
 * 		el: document.querySelector('.module-view-query-form-search'),
 * 		dependencies: [
 * 			{
 *				el: document.querySelector('#module-view-query-form-header'),
	*				dependencies: [] // (nested case handling to be done later)
 * 			},...
 * 		]
 * 	}
 * )
 */

/**
 * Enables dynamic header based calculations on the given element.
 *
 * To be used when an element that is positioned fixed/absolute, needs to recalculate
 * its `top` position value, based on the presence/absence of the top banner (single-line or multi-line) dynamically.
 *
 * @param { `HTMLElement` or `NodeList` or `{el: HTMLElement}` or `[ {el: HTMLElement}, ...]` } target
 * 	- target supports receiving dependent elements, so that delta can be added up
 *
 * target =
 * 	[{
 * 		el: doc.qSelector('.module-view-query-form-search'),
 * 		dependencies: [			// search element position is dependent on header element, add up header el's height in the top calc.
 * 			{
 *				el: doc.qSelector('#module-view-query-form-header'),
	*				dependencies: [] // (nested case handling to be done later)
 * 			},...
 * 		]
 * 	}]
 */
const hookDynamicBannerBasedCalc = (target) => {
	let targetEls = [];

	if (target instanceof HTMLElement) targetEls = [{ el: target }]
	else if (target instanceof NodeList) targetEls = [...target].map((_el) => ({ el: _el }))
	else if (target instanceof Object && target.el) targetEls = [target]
	else if (target instanceof Array) targetEls = target.filter((data) => data.el);

	// Now `targetEls` is an array of objects `[ {el: ''}, ...]`

	// Pushes the new target elements into the existing observer list - `bannerObserverEls`
	targetEls.forEach((obj) =>
		!bannerObserverEls.has(obj) && bannerObserverEls.add(obj) && doBannerHeightCalc(obj));
}

const getFilterObject = (condition, operator, value) => {
	return jsonStringify([{
		'condition': condition,
		'operator': operator,
		'value': value
	}]);
}

/**
 * @description callback for banner loaded event, that does the top calculation
 * if skipHeaderHeight set to true, calculation will not include top header height
 * stickyElemQuery is document querySelector string, indicating presence of sticky element,
 * mostly useful for position absolute elements, which position based on its relative parent, instead of root
 * when this property is provided, it will remove banner height
 * from deps height, and if no sticky elem found in dom, return without any affect.
 */
const doBannerHeightCalc = ({el, dependencies=[], setElmCustomProperty, skipHeaderHeight, stickyElemQuery, heightCalcUnit = '%', additionalTopSpacing}) => {
	if (!el) return;

	const headerTopBarEl = document.getElementById('header-top-bar');

	if (headerTopBarEl) {
		const headerHeight = skipHeaderHeight ? 0 : headerTopBarEl.offsetHeight;
		const dynamicBannerEl = document.querySelector('#fs-dynamic-banner');
		const stickyElem = stickyElemQuery ? document.querySelector(stickyElemQuery): null;
		const themeBannerEl = document.querySelector('.fs-theme-banner');
		const bannerHeight = dynamicBannerEl?.offsetHeight || 0; // if banner is present
		const themeBannerHeight = themeBannerEl?.offsetHeight || 0;

		// TODO [CLEANUP_CLASSIC_UI]: The dew_migration_banner banner height calculation is added for the DEW migration banner displayed prior to enforcing DEW globally. This can be removed once DEW is rolled out to all users.
		// START
		const dewMigrationBannerEl = document.querySelector('#dew_migration_banner');
		const dewMigrationBannerHeight = dewMigrationBannerEl?.offsetHeight || 0;
		// END

		const onboardingBannerEl = document.querySelector('#personalisation-header');
		let onboardingBannerHeight = onboardingBannerEl?.offsetHeight || 0;

		// stickyElemQuery is provided but that sticky elem not found, return without any changes.
		if (stickyElemQuery && !stickyElem) return;

		let top = 0;
		if (!stickyElem) {
			// TODO [CLEANUP_CLASSIC_UI]: Remove dewMigrationBannerHeight from this calculation when DEW is globally enforced
			top = bannerHeight + headerHeight + themeBannerHeight + onboardingBannerHeight + dewMigrationBannerHeight;
		}

		// add dependent fields `height` as delta to the calculated `top` value
		if (dependencies.length > 0) {
			const dependentsHeightSum = dependencies.reduce((sum, dep) => {
				if(dep.queryDepSelector) { //Used when dependent elements gets inserted newly or gets hidden and re-appear in dom
					const depEl = document.querySelector(dep.eleSelector);
					sum += (depEl?.offsetHeight || 0);
				} else {
					sum += (dep.el?.offsetHeight || 0);
				}
				return sum;
			}, 0);
			top += dependentsHeightSum;
		}

		if (stickyElem) {
			if (bannerHeight) {
				top = top - bannerHeight;
			}
			// TODO [CLEANUP_CLASSIC_UI]: Remove this dewMigrationBannerHeight handling when DEW is globally enforced
			if (dewMigrationBannerHeight) {
				top = top - dewMigrationBannerHeight;
			}
		}

		if (additionalTopSpacing) {
			top = top + additionalTopSpacing;
		}

		el.style.setProperty('top', `${top}px`);

		//setElmCustomProperty is used to set the custom property of the element
		if(setElmCustomProperty === 'height') {
			el.style.setProperty('height', `calc(100${heightCalcUnit} - ${top}px)`);
		}
	}
}

// Dynamic banner : Listen for the event triggered from legacy on banner load in
// `public/javascripts/itil/dynamic_banner_utils.js::renderBannerTemplates()`
// to adjust the position of the given element (which is expected to be positioned fixed or absolute)
window.addEventListener('bannerLoaded', () => bannerObserverEls.forEach(doBannerHeightCalc));

window.addEventListener('themeBannerClosed', () => bannerObserverEls.forEach(doBannerHeightCalc));

window.addEventListener('onboardingBannerPositionChanged', () => bannerObserverEls.forEach(doBannerHeightCalc));

// ----------------------------------------------------------



/**
 * Sidebar height calculation in New full page based on presence or absence of dynamic banner
 *
 * Since we dont use EMber StickyElement in new page, we rely on legacy 'is_header_stuck' class to detect sticky header
 */

const sidebarHeightCalcForNewFullPage = ({el, setElmCustomProperty, stickyState, heightCalcUnit = '%', additionalTopSpacing}) =>  {
	if (!el) return;

	const headerTopBarEl = document.getElementById('header-top-bar');

	if (headerTopBarEl) {
		const headerHeight = headerTopBarEl.offsetHeight;
		const dynamicBannerEl = document.querySelector('#fs-dynamic-banner')?.offsetHeight || 0;

		let top = headerHeight;
		if (!stickyState) {
			top = headerHeight + dynamicBannerEl;
		}

		//adding margin or padding if any
		if (additionalTopSpacing) {
			top = top + additionalTopSpacing;
		}

		el.style.setProperty('top', `${top}px`);

		//setElmCustomProperty is used to set the custom property of the element
		if(setElmCustomProperty === 'height') {
			el.style.setProperty('height', `calc(100${heightCalcUnit} - ${top}px)`);
		}
	}
}


/**
 * @description
 * To copy ticket attributes alone when we apply ticket templates on New ticket page
 * and skiping extra attributes
 *
 * @method copyAttributesOfFormFields
 * @param {Object} parent
 * @param {Object} child
 * @param {Array} fields
 *
 */

const copyAttributesOfFormFields = (parent, child, fields = [], options) => {
	let _isValid = (field, value) => {
		let valid = isPresent(value) && !(isObject(value) && isObjectEmpty(value));
		let fieldChoices = field.getChoices;
		if (valid && isPresent(fieldChoices) && Array.isArray(fieldChoices) && !Array.isArray(value)) {
			valid = fieldChoices.some(choice => choice[field.optionValuePath]?.toString() === value.toString());
		}

		return valid;
	};

	let _filterArrayValue = (field, value) => {
		let fieldChoices = field.getChoices;
		if (Array.isArray(value) && isPresent(fieldChoices)) {
			return value.filter(val => {
				return fieldChoices.some(choice => choice[field.optionValuePath]?.toString() === val.toString());
			});
		} else {
			return value;
		}
	}

	fields.forEach(field => {
		if (field.hidden && options.skipHiddenFields) {
			return;
		}
		const customFieldNamePrefix = 'customFields.';
		const isCustomField = field.name.includes(customFieldNamePrefix);
		const fieldName = isCustomField ? field.name.substring(customFieldNamePrefix.length) : camelize(field.name);
		let fieldValue = isCustomField ? parent.customFields?.[fieldName] : parent[fieldName];
		fieldValue = _filterArrayValue(field, fieldValue);
		if (_isValid(field, fieldValue)) {
			if (isCustomField) {
				child.customFields[fieldName] = fieldValue;
			} else {
				child[fieldName] = fieldValue;
			}
			if (field.fields) {
				copyAttributesOfFormFields(parent, child, field.fields, options);
			}
		}
		// unique field for module ticket
		else if(field.inputType === 'render-component' && field.name === 'addCC') {
			copyAttributesOfFormFields(parent, child, field.fields, options);
		}
	});

	return child;
}

const conditionalLogger = { log: () => {}, error: () => {}, group: () => {}, groupEnd: () => {} };
if (window.location.search.includes('debug=true')) {
    conditionalLogger.log = window.console.log;
    conditionalLogger.error = window.console.error;
    conditionalLogger.group = window.console.group;
    conditionalLogger.groupEnd = window.console.groupEnd;
}

/**
 *
 * @param {String} htmlString
 * @returns {String}
 *
 * @description It will return Froala editor content based on the html string passed. This method is used to get the value of Froala editor to validate the description field with ember cp validations.
 */
const getFroalaEditorContent = (htmlString) => {
	let div = document.createElement('div');
	div.innerHTML = htmlString;
	const hasImageTags = div.getElementsByTagName('img').length > 0;

	// When there are image tags, we have to return innerHTML as innerText will return empty string if there are only Images
	return hasImageTags ? div.innerHTML : div.innerText.trim();
}

/**
 * True when Froala HTML has no meaningful text (empty blocks / whitespace only) and no images.
 * Aligns with {@link getFroalaEditorContent} (used for description validation). Use when API
 * returns non-empty markup for a visually blank rich-text field (e.g. ticket template description).
 */
const isFroalaHtmlVisuallyEmpty = (htmlString) => {
	if (isEmpty(htmlString)) {
		return true;
	}
	const content = getFroalaEditorContent(htmlString.toString());
	return isEmpty((content ?? '').toString().trim());
};

const SCROLL_TRIGGER_DURATION = 200;
const scrollToAccordionContainer = (accordion, delay=SCROLL_TRIGGER_DURATION) => {
	const el = accordion.item?.panelWrapper?.closest(`.${CLASS_NAMES.list}`);
	setTimeout(() => el?.scrollIntoView({block: 'nearest'}), delay);
}

const expandAccordionWithErrorFields = (delay = 200) => {
	const accordionWithErrorFieldsList = document.querySelectorAll('.accordion-in-form.has-error-fields');
	accordionWithErrorFieldsList?.forEach((accordionWithErrorFields) => {
		const isExpanded = !!accordionWithErrorFields.querySelector('.ui-accordion-item-expanded');
		// if accordion is not expanded, then expand
		!isExpanded && accordionWithErrorFields.querySelector('.ui-accordion-header')?.click();
	});

	//scroll to first accordion that has errors
	setTimeout(() => document.querySelector('.accordion-in-form.has-error-fields')
	?.scrollIntoView({block: 'nearest'}), delay);
};

const openLinksInNewTab = (anchorLinkContainer) => {
	let elements = document.querySelectorAll('.' + anchorLinkContainer + ' a');
	[].forEach.call(elements, function(el) {
		el.target = '_blank';
	});
}

const removeInlineStyle = (wrapContainer) => {
	let elements = document.querySelectorAll('.' + wrapContainer + ' *');
	elements.forEach(e => {
		e.style.position && e.style.removeProperty('position');
	})
}

const unescapeHTMLEntities = (function() {
	var textArea = document.createElement('textarea');
	return function(message) {
	  textArea.innerHTML = message;
	  return textArea.value;
	};
})()

const isUnAuthStatus = (status, payload) => {
	const isAccountSuspended = isPresent(payload) && payload.code === 'account_suspended';
	const { Unauthorized, PaymentRequired, Forbidden } = HTTP_STATUS_CODES;
	const isInvalidStatus = [Unauthorized, PaymentRequired, Forbidden].indexOf(status) > -1;

	return (isInvalidStatus || isAccountSuspended);
}

/**
 *
 * @param {String} field - HTML element
 * @param {String} number - Fixed header height
 * @param {String} number - Fixed footer height
 * @description
 * - Scrolls field into view if its hidden behind header or footer
 */
const scrollFieldToFocus = (field, headerHeight = 0, footerHeight = 0, scrollBehavior = 'auto') => {
	if (field) {
		let elemBoundingRect = field.getBoundingClientRect();
		let distanceFromTop = elemBoundingRect.top;
		let distanceFromBottom = window.innerHeight - elemBoundingRect.bottom;
		if (distanceFromBottom < footerHeight || distanceFromTop < headerHeight) {
			field.scrollIntoView({ block: 'center', behavior: scrollBehavior });
		}
	}
}

/**
 *
 * @param {*} HTML element
 * @returns contentHtml without trailing '\n'
 * @description
 * - The presence of a (\n) at the end of contentHtml causes scrolling when selecting the content in the editor.
 * - To prevent the automatic scrolling, trailing (\n) is removed from the content before inserting it into the Editor.
 */
const trimNewlineAtEnd = (contentHtml) => {
	return contentHtml.endsWith('\n')
		? contentHtml.slice(0, -1)
		: contentHtml;
}

const reInitWorkspaceInlineManual = (topicId) => {
	if(window.inline_manual_player) {
		window.inline_manual_player.deactivate(topicId);
		window.inline_manual_player.update();
	}
}

const processCustomFieldsValue = (model, customFieldName, accountId, formFieldHash = {}) => {
	let customFields = model[customFieldName];
	if(customFields) {
		return Object.entries(customFields).reduce((finalObj, [key, value]) => {
			// For single lookup field and multiselect fields/lookup fields, Id/array Ids id has to be sent instead whole object
			if(Array.isArray(value)) {
				let fieldOptions = formFieldHash[key]?.choices || formFieldHash[`cf_${key}`]?.choices || [];
				value = value.map((val) => {
					// for multiselect field, need to send array of Ids instead of array of strings
					if (typeof val === 'string' && fieldOptions.length) {
						val = fieldOptions.find(({ value }) => value === val) || {};
						val = val.display_id || val.id;
					}
					return val && (val.id ? val.id : val)
				})
			} else if (typeof value === 'object') {
				value = value?.id;
			}
			finalObj[`${key}_${accountId}`] = value;
			return finalObj;
		}, {});
	}
	return '';
}

const serializeFields = (fields) => {
	return Object.entries(fields)
		.reduce((serializedValue, field) => {
			/**
			 * single dropdown - field[1] is array of strings
			 * multi dropdown - field[1] is array of objects
			 **/
			if(Array.isArray(field[1])) {
				field[1] = field[1].map(val => (val.id ?? val)).join(',');
			}
			field[1] = (field[1] !== null) ? encodeURIComponent(field[1]?.id || field[1]) : '';
			return serializedValue += `&field_hash[${field[0]}]=${field[1]}`;
		}, '');
}

/*
	Unwrap email text within the <> brackets
	eg: abc <abc@gmail.com> ----> abc@gmail.com
*/
const parseEmailText = (email) => {
	const regExp = /<(.+?)>/;

	if(regExp.test(email)) { //true when email wrapped within <>
		return regExp.exec(email)[1];
	}

	return email;
}

function calculateDropdownField(trigger, content, isRtl, minusLeft) {
	let { top, left, height, width, right } = trigger.getBoundingClientRect();
	let contentPosition = content.getBoundingClientRect();
	let triggerClientTop = top + Math.abs(document.body.getBoundingClientRect().top); //get the top of trigger relative to scrolling parent
	let remainingBelowPosition = Math.abs(document.body.scrollHeight - (triggerClientTop + height));
	let rightBoundary = left + 150;
	let style = {
		left: left - minusLeft,
		top: top + 32
	};

	let isSideBarOpen = document.querySelector('.page-sidebar');
	let remainingPosition = Math.abs(window.innerWidth - left);
	let isModalOpen = isPresent(trigger.closest('.ember-modal-body'));
	if (isPresent(isSideBarOpen) && !isModalOpen) {
		if (isRtl) {
			if (left < SIDEBAR_WIDTH) {
				style.left = left + (SIDEBAR_WIDTH - left);
			}
		}
		else {
			let tableWidth = window.innerWidth - SIDEBAR_WIDTH;
			remainingPosition = Math.abs(tableWidth - left);
		}
	}

	if (remainingPosition < contentPosition.width) {
		style.left = left - (contentPosition.width - remainingPosition);
	}

	if (isRtl && width > contentPosition.width) {
		style.left = left + width - contentPosition.width
	}

	if (remainingBelowPosition < contentPosition.height && triggerClientTop >= contentPosition.height) {
		style.top = top - contentPosition.height - 10;
	}

	//Align Dropdown respect to trigger in RTL
	if (isRtl && rightBoundary > right) {
		let offset = rightBoundary - right;
		let outerBoundary = window.innerWidth - 64;
		if (right > outerBoundary) {
			offset = offset + (right - outerBoundary);
		}
		style.left = style.left - offset;
	}
	return { style };
}

const insertCannedResponse = (froalaEditor, selectedCannedResponse, sharedAttachments, currentTheme) => {
	if (froalaEditor?.editor) {
		const cannedResponseContent = selectedCannedResponse.contentHtml;
		const contentToInsert = currentTheme ? currentTheme.getThemedContent(cannedResponseContent) : cannedResponseContent;
		froalaEditor.editor.html.insert(contentToInsert);

		/* model schema update */
		selectedCannedResponse.attachments.forEach((attachment) => {
			if (!sharedAttachments.includes(attachment)) {
				A(sharedAttachments).pushObject(attachment);
			}
		});

		froalaEditor.editor.events.focus();
	}
}

const COLUMN_FIELD_NAMES = {
	'created_by' : 'createdByDetails'
}

function getFromStorage(storage, key, errorValue, method = 'get') {
	let value = storage[method](key);
	if (!isEmpty(value)) {
		try {
			value = JSON.parse(value);
		} catch {
			value = errorValue;
		}
	}
	return value;
}

// Sets top and left position for popper cards as cursor position if top and left is not passed, also accepts horizontal and vertical delta
const setEmberTooltipElemPosition = (element, mouseEvent, { topPos, leftPos, offsetLeft, offsetTop }) => {
	let { top, left} = element.instance.reference.getBoundingClientRect();
	let content = element.instance.popper;

  left = leftPos? left : mouseEvent?.clientX;
	top = topPos? top : mouseEvent?.clientY;

	let style = { left: left + offsetLeft, top: top + offsetTop };

	content.style.left = `${style.left}px`;
	content.style.top = `${style.top}px`;

}
// Get feature name based on module
function getTPCRFeatureNameBasedOnModule(module) {
	return `ember_${module}`;
}

/**
 * @method navigateToModuleDetails
 * @param {Object} options
 * 	- {String} module : Singular module name
 *  - {String} entity : Entity record object (displayId will be used)
 *  - {String} urlHashParam : Url hash param to append to the url
 *  - {Event} event : Event from the DOM to check ctrlKey, metaKey values
 *  - {Boolean} openInNewTab : Open link in new tab ?
 *  - {String} queryParamName : Url query param name (defaults to 'editor')
 *  - {Boolean} isEmberDetailsEnabled : Custom check boolean, when 'currentAccount.hasTempFeature(`ember_${module}`)' is not sufficient
 *  - {Service} currentAccount : currentAccount service reference, to use `hasTempFeature()` method
 *  - {Router} router : router service reference, to use `transitionTo()` method
 */
const navigateToModuleDetails = (options) => {
	const {
		module,
		entity,
		entity: { displayId },
		urlHashParam = '',
		event,
		openInNewTab = false,
		queryParamName = 'editor',
		isEmberDetailsEnabled = null,
		currentAccount,
		router
	} = options;
	const modulePlural = pluralize(module);
	const newTab = event?.ctrlKey || event?.metaKey || openInNewTab; // `Ctrl` in Windows / `Cmd` in Mac
	const hasEmberDetails = isPresent(isEmberDetailsEnabled) ? isEmberDetailsEnabled : (['ticket', 'problem', 'change', 'release'].includes(module) ? true : currentAccount?.hasTempFeature?.(getTPCRFeatureNameBasedOnModule(module)));

	if(EMPLOYEE_JOURNEY_MODULES.includes(modulePlural)) {
		navigateToEmpJourneyDetails({ entity, newTab, router });
		return;
	}

	// 1. new tab ?
	if (newTab) {
		openUrl(modulePlural, displayId, true);
		return;
	}

	// 2. ember ?
	if (hasEmberDetails) {
		let hashParam;
		let options;

		if(Array.isArray(queryParamName) && Array.isArray(urlHashParam)) {
			let params = Object.fromEntries(queryParamName.map((key, index) => [key, urlHashParam[index]]));
			options = { queryParams: params };
		} else {
			hashParam = (urlHashParam === 'add_note') ? 'note' : urlHashParam;
			options = hashParam ? { queryParams: { [queryParamName]: hashParam } } : null;
		}

		let routeName = getShowPageRoute(modulePlural);

		options
			? router?.transitionTo?.(routeName, displayId, options)
			: router?.transitionTo?.(routeName, displayId);

		return;
	}

	// 3. legacy ?
	let legacyUrl = MODULE_URLS[modulePlural];
	if (legacyUrl) {
		legacyUrl = `/${legacyUrl}/${displayId}`;
		urlHashParam && (legacyUrl += `#${urlHashParam}`);
		openUrlInPjax(legacyUrl);
	}
};


/**
 * Navigates to employee journey (ONB / OFB) show page
 * 1. if parent ticket is created, the respective parent ticket show page will be opened
 * 2. if not, the support ticket's show page will be opened
 * 3. if clicked with cmd / ctrl button, the corresponding url will be opened in a new tab
 */
function navigateToEmpJourneyDetails({ entity, newTab, router }) {
	let url = entity.showPageUrl;
	if (newTab) {
		openUrl(url, null, true);
		return;
	}

	/** route transition to ticket show page of the EJ's parent ticket, if present */
	if (entity?.parentTicket?.human_display_id) {
		router?.transitionTo?.('tickets.show.index', entity.parentTicket.display_id);
		return;
	}

	/** opens the url directly through window.location.href */
	openUrl(url, null, false);
}

/*
	To know if modal is active in the page
	- ex : prevents user to accidently trigger keyboard shortcut while modal is opened
*/
const isModalActive = () => document.getElementById('modal-overlays')?.hasChildNodes();

const isReactModalActive = () => document.getElementById('react-overlay-container')?.hasChildNodes();

const convertImageToFileBinary = (imageContent) => {
	const splitSrc = imageContent.split(','),
				dataPattern = new RegExp('data:', 'g'),
				base64Pattern = new RegExp(';base64', 'g'),
				binary = window.atob(splitSrc[1]);
	let array = [];

	for (let i = 0; i < binary.length; i++) {
			array.push(binary.charCodeAt(i));
	}

	const uploadImg = new Blob([new Uint8Array(array)], {
			type: splitSrc[0].replace(dataPattern, '').replace(base64Pattern, '')
	});

	let formData = new FormData();
	formData.append('file', uploadImg);

	return formData;
}

const prepareErrorHandlingForFetch = (errorResponse) => {
	let errorObject = errorResponse?.errors ? errorResponse.errors[0] : {};

	let { code, field, message } = errorObject;
	errorObject.detail = {code, field, message};
	errorObject.title = errorResponse.description;
	['code', 'field', 'message'].forEach(item => delete errorObject[item]);

	return errorObject;
}

const parseRichTextToText = (richText) => {
	const temporaryElement = document.createElement('div');
	temporaryElement.innerHTML = richText;
	return temporaryElement.innerText.trim();
}

/**
 * checkAllImagesAreLoaded function is useful when you want to ensure that all images specified by a selector
 * have been completed it's loading before performing certain actions in your code.
 * It takes a CSS selector as an argument.
 * It returns a Promise that resolves when,
 *   - All images are successfully loaded.
 *   - All images are failed loading.
 *   - Some of them are loaded and rest of them are failed.
 *   - if no images are there in the specified selector.
 *
 * Current usage:
 *   - Used inside ticket print page.
 *
 * @example
 * <div class="img-gallery">
 *  <img>
 *  <img src="">
 *  <img src="http://somebrokenimageurl">
 *  <img src="http://somevalidimageurl">
 * </div>
 *
 * await checkAllImagesAreLoaded('.img-gallery img');
 *
 * @param {string} selector - css selector.
 * @returns {Object} - Promise which gets resolved when all images completed it's loading
 */

const checkAllImagesAreLoaded = (selector) => {
	return new Promise((resolve) => {
		const imgs = selector ? document.querySelectorAll(selector) : document.images;
		const totalImgsCount = imgs.length;
		let loadedImgsCount = 0;
		if(totalImgsCount === 0) {
			resolve();
		}
		const markImgAsLoaded = () => {
			loadedImgsCount++;
			if (loadedImgsCount === totalImgsCount) {
				resolve();
			}
		}
		for (let img of imgs) {
			if(img.complete) {
				markImgAsLoaded();
			} else {
				img.addEventListener('load', markImgAsLoaded);
				img.addEventListener('error', markImgAsLoaded);
			}
		}
	});
}

/**
 * Currying is a transformation of functions that translates a function from
 * callable as f(a, b, c) into callable as f(a)(b)(c).
 *
 * Performance benefits of currying:
 * - Enables partial application, allowing functions to be called in stages.
 * - Improves code reusability and composition.
 * - Helps to avoid passing the same variable again and again.
 * - Helps to create a higher order function.
 *
 * @example
 * const add = (a, b, c) => a + b + c; 	// `add` is the function to be curried
 * const curriedAdd = curry(add);
 * const add1 = curriedAdd(1);					// partial invocations are possible
 * const add2 = add1(2);
 * const result = add2(3); // 6 (1 + 2 + 3)
 *
 * @param {function} func - The function to be curried.
 * @returns {function} curried function - The curried version of the original function.
 */
const curry = func => (...args) =>
	args.length >= func.length
		? func.apply(this, args)
		: (...args2) => curry(func).apply(this, args.concat(args2));

/**
 * Method to extract the email from <> ( angular tag)
 * @param string
 * @return string
 * eg:
 * "Test User <test.user@abc.com> -> return test.user@abc.com
 * "test.user@abc.com" -> return test.user@abc.com
*/
const extractEmailFromAngularTag = (str) => {
	return EMAIL_VALIDATION_REGEX.test(str) ? str : parseEmailText(str);
}

/**
 * Function: getShowPageRoute
 * Description: Constructs a show page route for module, which can be either direct show route (module.show) or index route (module.show.index).
 * @param {string} module - The name of the module for which the route is constructed.
 * @returns {string} - The constructed route.
 */
const getShowPageRoute = (module) => {
	const showIndexRouteModules = ['tickets', 'changes'];
	return showIndexRouteModules.includes(module) ? `${module}.show.index` : `${module}.show`;
}

/**
 * Function: getStickyTopOffset
 * Description: For sticky elements, calculates the offset top height based on fixed banner elements
 * @param {number} top - Existing offset top value
 * @returns {number} - calculated sticky top offset
 */
const getStickyTopOffset = (stickyTopOffset = 64) => {
	let onboardingHeader = document.querySelector('#personalisation-header');
	if(onboardingHeader) {
		stickyTopOffset += onboardingHeader.offsetHeight;
	}

	// TODO [CLEANUP_CLASSIC_UI]: The dew_migration_banner height calculation is added for the DEW migration banner displayed prior to enforcing DEW globally. This can be removed once DEW is rolled out to all users.
	let dewMigrationBanner = document.querySelector('#dew_migration_banner');
	if(dewMigrationBanner) {
		stickyTopOffset += dewMigrationBanner.offsetHeight || 0;
	}

	return stickyTopOffset;
}

const appendAddnKeyBasedOnFlag = (translationKey, featureEnabled, additionalKey) => {
	return featureEnabled ? translationKey + additionalKey : translationKey;
}

const getAccountDomain = (currentAccount) => {
	return (ENV.environment === 'development') ? `http://${currentAccount.full_domain}:4000` : `https://${currentAccount.full_domain}`;
}

/**
 * nullifyEmptyObject({ name: {} }, 'name') -> { name: null }
 * @param {Object} obj
 * @param {String} key
 * @returns Object
 */
const nullifyEmptyObject = (obj, key) => {
	if (key in obj && isObjectEmpty(obj[key])) {
		obj[key] = null;
	}
	return obj;
}

/**
 * Tracks a custom event in the analytics platform with optional properties.
 *
 * @param {Object} param0 - The parameters for the tracking function.
 * @param {string} param0.eventName - The name of the event to track.
 * @param {Object} [param0.options={}] - Optional properties to associate with the event.
 */
const trackInAnalytics = ({ eventName, options = {} }) => {
	trackInUserPilot({ eventName, options });
};

const trackInUserPilot = ({ eventName, options = {} }) => {
	if (window.userpilot) {
		window.userpilot.track(eventName, options);
	}
};

const generateCopyTitle = (title, copyText) => {
	const copyRegex = new RegExp(`\\(${copyText} (\\d+)\\)$`);
	const match = title.match(copyRegex);

	if (match) {
		const copyNumber = parseInt(match[1], 10) + 1;
		return title.replace(copyRegex, `(${copyText} ${copyNumber})`);
	} else {
		return `${title} (${copyText} 1)`;
	}
};

/**
 * Observes a parent container and waits for a specific element to appear in the DOM.
 * Once the target element is detected, a callback function is triggered.
 *
 * @param {string} parentSelector - The CSS selector of the parent container to observe.
 * @param {string} targetElementSelector - The CSS selector of the specific element to wait for.
 * @param {Function} callback - The function to execute once the target element is detected.
 *
 * @returns {void} - This function does not return anything but triggers a callback when the element is found.
 *
 * @example
 * // Usage: Scroll to an element when it appears
 * waitForElementAndAct('#desc-attachment-list', '.list-file-item.selected', (element) => {
 *     element.scrollIntoView({ behavior: 'smooth', block: 'nearest' });
 * });
 */
const waitForElementAndAct = (parentSelector, targetElementSelector, callback) => {
	const parentElement = document.querySelector(parentSelector);

	if (!parentElement) return;

	const observer = new MutationObserver(() => {
		const targetElement = parentElement.querySelector(targetElementSelector);
		if (targetElement) { // Check if the target element is found
			callback(targetElement); // Execute the callback with the found element
			observer.disconnect(); // Stop observing after the element is detected
		}
	});

	// Observe changes in child elements and attribute changes (e.g., class modifications)
	observer.observe(parentElement, {
		childList: true,        // Detect when child elements are added/removed
		subtree: true,          // Observe the entire subtree (nested elements)
		attributes: true,       // Observe attribute changes
		attributeFilter: ['class'] // Only track changes in the 'class' attribute
	});
};

/**
 * Splits an array into smaller arrays (chunks) of a specified size.
 *
 * @param {Array} array - The array to be split into chunks.
 * @param {number} size - The size of each chunk. Must be a positive integer.
 * @returns {Array<Array>} An array containing the chunks, where each chunk is an array of the specified size.
 *
 * @example
 * // Splitting an array into chunks of size 2
 * const result = chunkArray([1, 2, 3, 4, 5], 2);
 * console.log(result); // [[1, 2], [3, 4], [5]]
 *
 * @example
 * // Handling an empty array
 * const result = chunkArray([], 3);
 * console.log(result); // []
 *
 * @note If the `size` parameter is greater than the length of the array, the entire array will be returned as a single chunk.
 * @note If `size` is less than or equal to 0, the function will return an empty array.
 */
function chunkArray(array, size) {
	const chunks = [];
	for (let i = 0; i < array.length; i += size) {
		chunks.push(array.slice(i, i + size));
	}
	return chunks;
}

/*
	This function replaces placeholders in a template string with actual values from a data object.

	Parameters
		entity: The namespace used in the placeholders (e.g., "user", "product")
		template: The string containing placeholders in format {{entity.property}}
		data: The object containing values to replace the placeholders

	Example usage:
		const userTemplate = "Hello {{user.firstName}}, your email is {{user.email}}";
		const userData = {
			firstName: "John",
			email: "john@example.com"
		};

		const result = resolvePlaceholders("user", userTemplate, userData);
		Result: "Hello John, your email is john@example.com"
*/
const resolvePlaceholders = (entity, template, data) => {
	// Regex to match placeholders like {{entity.property}} and capture property name
	const placeholderRegex = new RegExp(`\\{\\{${entity}\\.(\\w+)\\}\\}`, 'g');

	return template?.replace(placeholderRegex, (match, property) => {
		// Now 'property' will contain just the property name (email, firstName, etc.)
		return data?.[property] ?? '';
	});
}

const getDomain = (url) => {
	try {
		return new URL(url).hostname;
	} catch {
		return null;
	}
};


// Utility to build API URLs with params
function buildUrl(apiUrl, params = {}) {
	return apiUrl.replace(/\{(\w+)\}/g, (_, key) => {
		const value = params[key];
		return value != null ? String(value) : `{${key}}`;
	});
}

/**
 * Function to get a language name from the LANGUAGES array by language code
 * @param {string} code - The language code to search for (e.g., 'en', 'fr', 'es')
 * @returns {string} - The language name if found, '' otherwise
 */
const getLanguageNameByCode = (code) => {
    if (!code) return '';
	const language = LANGUAGES.find(language => language.code === code);
    return language?.name || '';
};

/**
 * Get clean data which was present before dirty state
 */
const getCleanJSON = (record) => {
	if (!record) return {};
	if (!record.hasDirtyAttributes) {
		return record.toJSON();
	}
	let cleanJSON = record.toJSON();
	let changedAttributes = record.changedAttributes();
	Object.keys(changedAttributes).forEach((attr) => {
		cleanJSON[attr] = changedAttributes[attr][0];
	});
	return cleanJSON;
}

/**
 * Returns cloned JSON of the record without hasMany relationships
 * @param {String} moduleName - The model name (e.g., 'ticket', 'change')
 * @param {Object} record - The Ember Data model record
 * @returns {Object} - JSON
 */
const getRecordJsonWithoutHasMany = (moduleName, record) => {
	const json = record.toJSON();
	const store = record.store;

	store.modelFor(moduleName).relationshipsByName.forEach((relationship, key) => {
		if (relationship.kind === 'hasMany' && json[key] !== undefined) {
			delete json[key];
		}
	});

	return json;
}

/**
 * Returns test value if in test environment, otherwise returns production value
 * @param {Object} options - Configuration object
 * @param {*} options.prod - Value to use in production/development environments
 * @param {*} [options.test=100] - Value to use in test environment (defaults to 100)
 * @returns {*} The appropriate value based on environment
 * @example
 * const POLLING_INTERVAL = getEnvValue({ prod: 3000, test: 100 }); // 3000 in production, 100 in test
 */
const getEnvValue = ({ prod, test = 100 }) => {
	return ENV.environment === 'test' ? test : prod;
};

export {
	snakeCaseToCamelCase,
	camelCaseToSnakeCase,
	jsonStringify,
	isObjectEmpty,
	deepCloneNestedObject,
	deepMergeObject,
	isJsonValid,
	safeJsonParse,
	openUrl,
	openUrlInPjax,
	MODULE_URLS,
	EMBER_MODULE_URLS,
	invertObject,
	regExpMatchAll,
	validateRegex,
	convertChoiceIdToString,
	ARRAY_UTILS,
	OBJECT_UTILS,
	JSON_UTILS,
	StringUtils,
	roundOffToK,
	pad,
	hookDynamicBannerBasedCalc,
	sidebarHeightCalcForNewFullPage,
	unescapeHtml,
	conditionalLogger,
	copyAttributesOfFormFields,
	getAttrForLink,
	getFilterObject,
	getFroalaEditorContent,
	isFroalaHtmlVisuallyEmpty,
	scrollToAccordionContainer,
	openLinksInNewTab,
	removeInlineStyle,
	unescapeHTMLEntities,
	isUnAuthStatus,
	scrollFieldToFocus,
	processCustomFieldsValue,
	reInitWorkspaceInlineManual,
	serializeFields,
	getFileExtension,
	parseEmailText,
	calculateDropdownField,
	insertCannedResponse,
	getFromStorage,
	COLUMN_FIELD_NAMES,
	setEmberTooltipElemPosition,
	getTPCRFeatureNameBasedOnModule,
	navigateToModuleDetails,
	isModalActive,
	isReactModalActive,
	convertImageToFileBinary,
	prepareErrorHandlingForFetch,
	parseRichTextToText,
	checkAllImagesAreLoaded,
	curry,
	extractEmailFromAngularTag,
	getShowPageRoute,
	expandAccordionWithErrorFields,
	getStickyTopOffset,
	appendAddnKeyBasedOnFlag,
	getAccountDomain,
	nullifyEmptyObject,
	trackInAnalytics,
	trimNewlineAtEnd,
	deepCloneNestedObjectWithFunctions,
	generateCopyTitle,
	nativeFormSubmit,
	waitForElementAndAct,
	chunkArray,
	resolvePlaceholders,
	getDomain,
	buildUrl,
	getLanguageNameByCode,
	trackInUserPilot,
	getCleanJSON,
	getRecordJsonWithoutHasMany,
	getEnvValue
};
