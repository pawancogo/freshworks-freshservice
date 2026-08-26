import { Factory } from 'ember-cli-mirage';
import faker from 'faker';

const TYPES = ['Catalog::RequestedItem'];

export default Factory.extend({
    cc_emails() {
        return [];
    },
    bcc_email() {
        return [];
    },
    quoted_text: "",
    attachments() {
        return [
            {
                attachable_type: faker.random.arrayElement(TYPES),
                canonical_path: `/helpdesk/attachments/${faker.random.number()}`,
                canonical_url: faker.internet.url(),
                has_access: true,
                id: faker.random.number(),
                name: `${faker.random.word()}.png`,
                size: faker.random.number(),
                parent_id: faker.random.number(),
            }
        ]
    }
})