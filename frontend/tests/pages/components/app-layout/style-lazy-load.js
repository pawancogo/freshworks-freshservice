import {
	create,
	isPresent,
	collection
} from 'ember-cli-page-object';

// style sheets
let samLtr = '[data-test-id=sam-ltr]';
let solutionsLtr = '[data-test-id="solutions-ltr"]';

let samRtl = '[data-test-id=sam-rtl]';
let solutionsRtl = '[data-test-id=solutions-rtl]';
let rtlStyles = 'link.rtl';

export default create({
	//setting container as default container is #ember-testing
	testContainer: 'head',

	// element present?
	samLtrLoaded: isPresent(samLtr),
	solutionsLtrLoaded: isPresent(solutionsLtr),
	samRtlLoaded: isPresent(samRtl),
	solutionsRtlLoaded: isPresent(solutionsRtl),

	solutionsLtrStyles: collection(solutionsLtr),

	// clearing out rtl css from header
	clearRtlStyles() {
		document.querySelectorAll(rtlStyles).forEach(elem => elem.remove())
	}
});
