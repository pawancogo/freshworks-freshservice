import { FOCUSSABLE_SELECTOR } from 'freshservice/constants/common/a11y-selectors';

export default {
	getPrevItem: (activeElement, elements) => {
		let prevElemIndex = elements.length - 1;

		elements && elements.forEach((item, i) => {
			if(item === activeElement && i > 0)
				prevElemIndex = (i-1);
		});

		return elements[prevElemIndex];
	},

	getNextItem: (activeElement, elements) => {
		let nextElemIndex = 0;

		elements && elements.forEach((item, i) => {
			if(item === activeElement && i < (elements.length-1))
				nextElemIndex = i+1;
		});

		return elements[nextElemIndex];
	},

	searchResultTranslationPath: (resultLength) => {
		if(!resultLength) return 'fs.common.no_results_found';

		return (resultLength === 1) ? 'fs.common.search_result_found' : 'fs.common.search_results_found';
	},

	announceInLiveRegion: (selector, text) => {
		let el = document.querySelector(selector);
		if(el) {
			el.innerHTML = '';
			el.innerHTML = text;
		}
	},

	focusToElement: (selector) => {
		let el = document.querySelector(selector);
		el && el.focus();
	},

	focusFirstInsideAContainer: (container = document) => {
		container.querySelector(FOCUSSABLE_SELECTOR)?.focus();
	}
}
