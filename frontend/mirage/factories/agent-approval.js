import { Factory } from 'ember-cli-mirage';
import faker from "faker";

export default Factory.extend({

    id(i) {
        return `${i}`;
    },

    approval_url(i) {
        return `${i}`; 
    },

    approval_sent(i) {
        return `${i}`; 
    },

    approvable() {
        return {
            human_display_id: faker.random.number({ min: 1, max: 99 }),
            priority: faker.random.number({ min: 1, max: 4 }),
            status: faker.random.number({ min: 1, max: 4 }),
            subject: faker.random.word()
        }
    }
});

