import {
    create,
    text
} from "ember-cli-page-object";

const SELECTORS = {
    ADD_INTEGRATIONS_TITLE: "[data-test-id='add-integrations-title']",
    ADD_INTEGRATIONS_SUBTITLE: "[data-test-id='add-integrations-subtitle']",
    ADD_INTEGRATIONS_LINK: "[data-test-id='add-integrations-link']",
    ADD_INTEGRATIONS_EXTERNAL_LINK: "[data-test-id='add-integrations-ex-link']",
}

export default create({
    titleText: text(SELECTORS.ADD_INTEGRATIONS_TITLE),
    subtitleText: text(SELECTORS.ADD_INTEGRATIONS_SUBTITLE),
    linkText: text(SELECTORS.ADD_INTEGRATIONS_LINK),
    externalLinkText: text(SELECTORS.ADD_INTEGRATIONS_EXTERNAL_LINK)
});