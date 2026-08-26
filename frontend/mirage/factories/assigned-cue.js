import { Factory } from 'ember-cli-mirage';
import faker from "faker";

export default Factory.extend({
  id(i) {
    return 156 + i; 
  },
  summary_text(i) {
    return `Assigned Insights ${6 + i}`; 
  },
  is_assigned: true,
  ticket_display_id(i) {
    return 166 + i; 
  },
  subject(i) {
    return `Knowledge Insight Reported: Assigned Insights ${6 + i}`; 
  },
  created_at() {
    return faker.date.recent(30).toISOString(); 
  },
  human_display_id(i) {
    return `INC-${166 + i}`; 
  },
  status_name: 'Open',
  responder_name: 'FSAgent1 Automation',
  responder() {
    return {
      avatar_url: faker.image.avatar(), 
      email: faker.internet.email(), 
      id: faker.random.number({ min: 1000, max: 2000 }),
      job_title: null,
      name: 'FSAgent1 Automation',
    };
  },
});
