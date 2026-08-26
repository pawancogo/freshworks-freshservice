import {
  create,
  text,
	value,
  isPresent,
	fillable,
	clickable
} from "ember-cli-page-object";

// Selectors
const SELECTORS = {
  CONFIG_PAYLOAD_INTEGRATION_NAME: "[data-test-id='alert-int-name']",
  CONFIG_PAYLOAD_TITLE: "[data-test-id='config-payload-title']",
  CONFIG_PAYLOAD_HELPTEXT1: "[data-test-id='config-payload-helptext1']",
  CONFIG_PAYLOAD_HELPTEXT2: "[data-test-id='config-payload-helptext2']",
  CONFIG_PAYLOAD_EX_LINK: "[data-test-id='config-payload-ex-link']",
  CONFIG_PAYLOAD_CONTENT: "[data-test-id='config-payload-content']",
	SAVE_PAYLOAD_BTN: "[data-test-btn='save-integration-details']",
}

export default create({
  integrationNameText: text(SELECTORS.CONFIG_PAYLOAD_INTEGRATION_NAME),
  titleText: text(SELECTORS.CONFIG_PAYLOAD_TITLE),
  helptext1Text: text(SELECTORS.CONFIG_PAYLOAD_HELPTEXT1),
  helptext2Text: text(SELECTORS.CONFIG_PAYLOAD_HELPTEXT2),
  externalLinkText: text(SELECTORS.CONFIG_PAYLOAD_EX_LINK),
  contentText: isPresent(SELECTORS.CONFIG_PAYLOAD_CONTENT),
	fillInCustomPayload: fillable(SELECTORS.CONFIG_PAYLOAD_CONTENT),
	customPayloadText: value(SELECTORS.CONFIG_PAYLOAD_CONTENT),
	savePayload: clickable(SELECTORS.SAVE_PAYLOAD_BTN)
});
