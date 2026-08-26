import { Factory, association } from "ember-cli-mirage";
import faker from "faker";

const STATUS = ['draft', 'published'];

export default Factory.extend({
  id(i) {
    return ++i;
  },
  name() {
    return `V-${faker.random.number({ min: 1, max: 99 })}`;
  },
  updated_at() {
    return faker.date.past().toISOString();
  },
  created_at() {
    return faker.date.past().toISOString();
  },
  article_id() {
    return association();
  },
  status() {
    return STATUS[faker.random.number({ min: 0, max: 1 })];
  },
  restored_from() {
    return null;
  },
  updated_by() {
    return {
			id: 1,
			name: 'Sample'
		}
  },
  cerated_by() {
    return { id: 1, name: "Sample" };
  },

  title() {
    return faker.lorem.sentence();
  },
  description() {
    return faker.lorem.paragraph();
  },
  attachments() {
    return [];
  },
  cloudFiles() {
    return [];
  },
  meta() {
    return {};
  }
});
