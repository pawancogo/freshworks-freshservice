import { later } from '@ember/runloop';

/**
 * Generic DOM Utility functions
 * (feel free to add more based on the need)
 *
 * @author Vignesh Kumar <vignesh.kumar@freshworks.com>
 */

// import { isObjectEmpty } from 'freshservice/utils/common';

/**
 * Ensures the event handler is hooked only once on the element
 * To be used where ever there is a need to remove and add event listener simultaneously
 *
 * @param {HTMLElement} el
 * @param {String} eventName
 * @param {Function} eventHandler
 */
const setEventListener = (el, eventName, eventHandler) => {
	el.removeEventListener(eventName, eventHandler);
	el.addEventListener(eventName, eventHandler);
	return el;
};

// /**
//  * Sets multiple attributes on a dom element via a single call [not being used]
//  *
//  * @param {HTMLElement} el
//  * @param {Object} attrs
//  * @example setAttributes(el, {'aria-label': 'x', 'role': 'y', 'tabindex' : '0'})
//  */
// const setAttributes = (el, attrs) => {
// 	if (!el || isObjectEmpty(attrs)) {
// 		return;
// 	}
// 	Object.keys(attrs).forEach((a) => el.setAttribute(a, attrs[a]));
// 	return el;
// };

// /**
//  * Removes multiple attributes on a dom element via a single call [not being used]
//  *
//  * @param {HTMLElement} el
//  * @param {Object} attrs
//  */
// const removeAttributes = (el, attrs) => {
// 	if (!el || isObjectEmpty(attrs)) {
// 		return;
// 	}
// 	Object.keys(attrs).forEach((a) => el.removeAttribute(a, attrs[a]));
// 	return el;
// };

// /**
//  * Returns all the siblings (both previous and next) of the given element [not being used]
//  *
//  * @param {HTMLElement} el: target element
//  * @param {} dir: direction of siblings required - 'prev' | 'next' | falsy(both) - Optional
//  * @param {Boolean} withTextNodes
//  * @returns { before: HTMLElement[], after: HTMLElement[] }
//  * @example
//  * sample dom --> <parent> <el-1> <el-2> <el-3> <el-4> <el-5> </parent>
//  * getSiblings(<el-3>) --> { before: [<el-1>, <el-2>], after: [<el-4>, <el-5] }
//  */
// const getSiblings = (el, dir, withTextNodes) => {
// 	if (!el || !el.parentNode) return;

// 	let siblings = [...el.parentNode[withTextNodes ? 'childNodes' : 'children']];
// 	let index = siblings.indexOf(el);

// 	if (!dir || dir === 'before' || dir === 'prev') {
// 		siblings.before = siblings.slice(0, index);
// 	}
// 	if (!dir || dir === 'after' || dir === 'next') {
// 		siblings.after = siblings.slice(index + 1);
// 	}

// 	return siblings;
// };

/**
 * Swap two nodes --> move `nodeA` to before `nodeB`
 *
 * @param {HTMLElement} nodeA
 * @param {HTMLElement} nodeB
 */
const swapElements = function (nodeA, nodeB) {
	const parentA = nodeA.parentNode;
	const siblingA = nodeA.nextSibling === nodeB ? nodeA : nodeA.nextSibling;

	// Move `nodeA` to before the `nodeB`
	nodeB.parentNode.insertBefore(nodeA, nodeB);

	// Move `nodeB` to before the sibling of `nodeA`
	parentA.insertBefore(nodeB, siblingA);
};

/**
 * Check if element is visible on screen
 *
 * @param {HTMLElement} domElement
 */
const checkIfDOMVisibleOnScreen = function (domElement) {
	let rect = domElement.getBoundingClientRect();
	let viewHeight = Math.max(document.documentElement.clientHeight, window.innerHeight);
	return !(rect.bottom < 0 || rect.top - viewHeight >= 0);
}

/**
 * Scrolls the specified element into view and highlights it.
 * Adds the 'highlight' class to the element, scrolls it into view with the specified options,
 * and removes the 'highlight' class after 3 seconds.
 *
 * @param {string|HTMLElement} target - The selector or element to scroll into view and highlight.
 * @param {Object} [options={}] - Optional settings for the scrollIntoView method.
 * @param {string} [options.behavior='auto'] - Defines the transition animation. Can be 'auto' or 'smooth'.
 * @param {string} [options.block='start'] - Defines vertical alignment. Can be 'start', 'center', 'end', or 'nearest'.
 * @param {string} [options.inline='nearest'] - Defines horizontal alignment. Can be 'start', 'center', 'end', or 'nearest'.
 */

const scrollAndHighlightElement = (target, options = {}) => {
	const element =
		typeof target === 'string' ? document.querySelector(target) : target;

	const defaultOptions = {
		behavior: 'smooth',
		block: 'center',
		inline: 'nearest',
	};
	const scrollOptions = { ...defaultOptions, ...options };
	if (element) {
		element.scrollIntoView(scrollOptions);
		element.classList.add('highlight-element');
		later(() => {
				element.classList.remove('highlight-element');
		}, 1000);
  }
};

export {
	setEventListener,
	swapElements,
	checkIfDOMVisibleOnScreen,
	scrollAndHighlightElement
};
