import { Factory } from "ember-cli-mirage";
import faker from 'faker';

export default Factory.extend({
  display_name() {
    return faker.lorem.words(2);
  },
  url() {
    return faker.internet.url();
  },
	sharepoint_connector_id: "1"
});