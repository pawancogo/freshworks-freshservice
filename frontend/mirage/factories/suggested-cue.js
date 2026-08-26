import { Factory } from 'ember-cli-mirage';
import faker from "faker";

export default Factory.extend({
    id(i) {
      return 26790 + i; 
    },
    group_id: 3132,
    summary_text(i) {
      return `Assigned Insights ${16 + i}`;
    },
    label(i) {
      return `Assigned Insights ${16 + i}`;
    },
    mentions_count() {
      return faker.random.number({ min: 10, max: 100 }); 
    },
    is_trending() {
      return faker.random.boolean(); 
    },
    trending_perc() {
      return faker.random.number({ min: 10.0, max: 50.0, precision: 0.1 }); 
    },
    trending_percentage() {
      return this.trending_perc; 
    },
    is_helpful() {
      return faker.helpers.randomize([true, false, null]);
    },
  });
