import {
    create,
    text,
    value
} from "ember-cli-page-object";

// Selectors
const SELECTORS = {
	INTEGRATION_TITLE: "[data-test-id='integration-title']",
	INTEGRATION_DESC: "[data-test-field-name='description'] textarea"
}

export default create({
	pageTitle: text(SELECTORS.INTEGRATION_TITLE),
	integrationDesc: value(SELECTORS.INTEGRATION_DESC)
});