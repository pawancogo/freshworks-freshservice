import {
  create,
  text,
  isPresent
} from "ember-cli-page-object";

// Selectors
const SELECTORS = {
  ALERT_PAYLOAD_INT_NAME: "[data-test-id='alert-int-name']",
  ALERT_PAYLOAD_TITLE: "[data-test-id='alert-payload-title']",
  ALERT_PAYLOAD_CONTENT: "[data-test-id='alert-payload-content']",
}

export default create({
  integrationNameText: text(SELECTORS.ALERT_PAYLOAD_INT_NAME),
  titleText: text(SELECTORS.ALERT_PAYLOAD_TITLE),
  contentText: isPresent(SELECTORS.ALERT_PAYLOAD_CONTENT)
});