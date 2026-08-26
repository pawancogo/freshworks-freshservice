import { Factory } from 'ember-cli-mirage';
import faker from "faker";
import deepMerge from 'deepmerge';

export default Factory.extend({
	id(i) {
        return ++i;
    },
    name() {
        return faker.random.word();
    },
    locale() {
        return {
            texts: {
                display_name: faker.lorem.word(),
                overview: faker.lorem.sentence(),
                description: faker.lorem.sentence()      
            }
        }
    },
    configs(i) {
        return {
            installed_app_id: ++i
        }
    },
    app_id(i) {
        return ++i
    },
    installed() {
        return false
    },
    display_name() {
        return faker.random.word();
    },
    location() {
        return 'ticket_sidebar'
    },
    appInstance() {
        return {
            workspaceId: null,
        };
    },
    element() {
        return {
            addEventListener: () => { },
            removeEventListener: () => { },
        };
    },
    trigger() {
        return () => { };
    },
    
    afterCreate(app) {
        if (app.attrs) {
            deepMerge(app, app.attrs);
        }
    }
})
