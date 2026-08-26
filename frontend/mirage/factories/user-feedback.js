import { Factory } from 'ember-cli-mirage';
import faker from 'faker';

export default Factory.extend({
  feature_type() {
    return faker.random.number({ min: 0, max: 5 });
  },
  context_id() {
    return this.metadata.context_id;
  },
  parent_context_id() {
    return this.metadata.parent_context_id;
  },
  sentiment() {
    return faker.random.arrayElement(['positive', 'negative']);
  }
});
