import { Factory } from "ember-cli-mirage";
import faker from "faker";

export default Factory.extend({
  entrypoint_id() {
    return `${faker.random.number()}`;
  },
  name() {
    return faker.name.firstName();
  },
  url() {
    return faker.internet.url();
  }
});
