import { attribute, create } from "ember-cli-page-object";

export default create({
  registryUrl: attribute('registry-url', '[app-id]'),
  appProps: attribute('data-test-appprops', '[app-id]')
});
