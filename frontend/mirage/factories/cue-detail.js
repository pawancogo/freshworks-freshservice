import { Factory, trait } from 'ember-cli-mirage';
import faker from 'faker';

export default Factory.extend({
  id(i) { return 100 + i; },
  summary_text() { return faker.lorem.sentence(); },
  mentions_count() { return faker.random.number({ min: 1, max: 100 }); },
  tickets_count() { return faker.random.number({ min: 1, max: 10 }); },
  is_assigned() { return faker.random.boolean(); },
  trending_percentage() { return faker.random.number({ min: 0, max: 100, precision: 0.1 }); },
  is_trending() { return faker.random.boolean(); },
  keywords() {
    return faker.helpers.shuffle([
      'issue', 'error', 'performance', 'connectivity', 'authentication',
      'configuration', 'access', 'system', 'data', 'support'
    ]);
  },
  mentionsOverDays: null,
  trendingOverDays: null,
  feedback() { return {}; },
  
  tickets() {
    return {
      details: Array.from({ length: 3 }, () => ({
        ticket_display_id: faker.random.number({ min: 1, max: 100 }),
        subject: faker.lorem.words(3),
        created_at: faker.date.recent().toISOString(),
        human_display_id: `INC-${faker.random.number({ min: 1, max: 100 })}`,
        group_name: faker.company.companyName(),
        responder_name: faker.name.findName(),
        responder: faker.random.boolean() ? {
          avatarUrl: faker.image.avatar(),
          email: faker.internet.email(),
          id: faker.random.number({ min: 1000, max: 9999 }),
          jobTitle: faker.name.jobTitle(),
          name: faker.name.findName()
        } : {}
      }))
    };
  },

  withTickets: trait({
    afterCreate(knowledgeCue, server) {
      knowledgeCue.update({
        tickets: server.createList('ticket', 3, { knowledgeCue })
      });
    }
  })
});
