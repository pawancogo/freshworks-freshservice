import { Factory } from 'ember-cli-mirage';
import faker from 'faker';

const PHASE_STATUSES = [
  "COMPLETED",
  "IN_PROGRESS",
  "SKIP_IN_PROGRESS",
  "SKIPPED",
  "CANCELLATION_IN_PROGRESS",
  "CANCELLED",
  "TO_BE_INITIATED",
  "FAILED"
];

export default Factory.extend({
  id(i) {
    return ++i;
  },

  display_id(i) {
    return ++i;
  },

  title() {
    return faker.lorem.words(5);
  },
  
  status() {
    return faker.random.arrayElement(PHASE_STATUSES);
  }
});
