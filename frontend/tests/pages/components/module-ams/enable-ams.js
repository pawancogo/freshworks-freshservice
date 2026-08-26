import {
    create,
    text
} from "ember-cli-page-object";

const SELECTORS = {
    ENABLE_AMS_TITLE: "[data-test-id='enable-ams-title']",
    ENABLE_AMS_SUBTITLE: "[data-test-id='enable-ams-subtitle']",
    ENABLE_AMS_BUTTON: "[data-test-id='enable-ams-button']",
    ENABLE_AMS_EXTERNAL_LINK: "[data-test-id='enable-ams-ex-link']",
}

export default create({
    titleText: text(SELECTORS.ENABLE_AMS_TITLE),
    subtitleText: text(SELECTORS.ENABLE_AMS_SUBTITLE),
    buttonText: text(SELECTORS.ENABLE_AMS_BUTTON),
    externalLinkText: text(SELECTORS.ENABLE_AMS_EXTERNAL_LINK)
});