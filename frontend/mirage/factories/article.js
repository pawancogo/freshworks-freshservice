import { Factory } from "ember-cli-mirage";
import faker from "faker";

export default Factory.extend({
  id(i) {
    return ++i;
  },
  title() {
    return faker.lorem.words(3);
  },
  description() {
    return faker.lorem.paragraph();
  }
});
