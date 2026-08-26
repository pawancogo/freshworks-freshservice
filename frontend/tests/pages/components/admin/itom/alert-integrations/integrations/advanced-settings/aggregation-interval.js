import { create, text, fillable } from 'ember-cli-page-object';

const SELECTORS = {
	ERROR_MSG: '.form-field--errors',
	AGGREGATION_INTERVAL_INPUT: "[data-test-id='aggregation-interval-input'] input",
};
export default create({
	errorMsg: text(SELECTORS.ERROR_MSG),
	fillAggregationInterval: fillable(SELECTORS.AGGREGATION_INTERVAL_INPUT),
});
