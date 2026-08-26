import { Factory } from 'ember-cli-mirage';

export default Factory.extend({

    id(i) {
        return `${i}`;
    },

    user_id(i) {
        return `${i}`; 
    },

    license_id(i) {
        return `${i}`; 
    },

    created_at: "2019-09-18T09:06:36Z",

    updated_at: "2019-09-18T09:06:36Z",
          
    allocated_date: "2019-04-13T08:04:43Z",

    first_used: "2019-01-09T03:04:26Z",

    last_used: "2019-09-17T01:19:31Z",

    sources: ["src1", "src2"]

});
