import { Factory } from 'ember-cli-mirage';
import faker from 'faker';

// (model's actual attrs are underscore-cased and simple getters & traits are camel-cased)
export default Factory.extend({
    ticket_reply() {
        return faker.random.boolean();
    },
    ticket_status_change() {
        return faker.random.boolean();
    },
    change_approval() {
        return faker.random.boolean();
    },
    sr_approval() {
        return faker.random.boolean();
    }
});