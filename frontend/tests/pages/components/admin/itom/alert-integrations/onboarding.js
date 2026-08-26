import {
    create,
    text
} from "ember-cli-page-object";

// Selectors
const SELECTORS = {
	ONBOARDING_TITLE: "[data-test-id='ams-onboarding-title']",
	ONBOARDING_DESC: "[data-test-id='ams-onboarding-description']",
	ONBOARDING_BUTTON: "[data-test-id='ams-onboarding-button']",
	ONBOARDING_IMAGE: "[data-test-id='ams-onboarding-image']",
}

export default create({
	titleText: text(SELECTORS.ONBOARDING_TITLE),
	descriptionText: text(SELECTORS.ONBOARDING_DESC),
	buttonText: text(SELECTORS.ONBOARDING_BUTTON),
});