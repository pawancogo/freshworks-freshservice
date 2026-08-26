import { Factory } from 'ember-cli-mirage';
import faker from 'faker';

export default Factory.extend({
  actor() {
    return {
      id: Math.floor(Math.random(100)),
      name: faker.name.firstName()
    }
  },
  content() {
    return faker.lorem.sentence(20)
  },
  created_at() {
    return faker.date.past().toISOString();
  },
})
