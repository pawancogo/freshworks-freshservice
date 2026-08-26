import { Factory } from 'ember-cli-mirage';
import faker from 'faker';

const ACTIONS = ['Purchased', 'Consumed'];

export default Factory.extend({
  actor() {
    return {
      id: faker.random.uuid(),
      name: faker.name.firstName(),
      email: faker.internet.email()
    }
  },
  content() {
    return faker.lorem.sentence(20)
  },
  created_at() {
    return faker.date.past().toISOString();
  },
  action() {
    return faker.random.arrayElement(ACTIONS);
  },
  start_token(i) {
    if((i+1) % 20 === 0) {
      return faker.random.uuid()
    }
    return null;
  }
})
