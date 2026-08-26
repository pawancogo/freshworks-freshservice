import { Factory } from 'ember-cli-mirage';
import faker from "faker";

export default Factory.extend({
  email() {
    return faker.internet.email();
  },
  realms() {
    return {
        ms_teams: {
            first_name: faker.name.firstName(),
            last_name: faker.name.lastName(),
            profile_image_url: faker.lorem.sentence(),
            status: '1',
            role: '2',
            deleted: 'false',
            realm_user_id: faker.random.number(),
            version: 1
        }
    }
  }
});
