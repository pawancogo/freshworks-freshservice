import { Factory } from 'ember-cli-mirage';

const statusNames = ["Awaiting information", "Cancelled", "Being processed", "Completed"];

export default Factory.extend({
  subject() {
    return 'Employee onboarding request';
  },

  status() {
    return 3;
  },

  status_name() {
    return statusNames[this.status - 1];
  },

  created_at() {
    return new Date().toISOString();
  },

  stakeholders_info() {
    return [];
  },

  parent_ticket() {
    if(this.status === 3) {
      return {
        id: 1,
        closed_child_tickets: 2,
        total_child_tickets: 5,
		    display_id: 1
      }
    }
  }
})
