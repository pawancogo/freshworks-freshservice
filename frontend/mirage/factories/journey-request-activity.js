import { Factory, trait } from 'ember-cli-mirage';
import faker from 'faker';
import { ACTIVITY_TYPE_MAP, JOURNEY_ENTITY_STATUS_MAP } from 'freshservice/constants/module-journeys';
import AGENT_GROUPS from "freshservice/mirage/fixtures/agents_groups";

const ACTIVITY_TYPES = Object.keys(ACTIVITY_TYPE_MAP);
const STATUSES = [
  JOURNEY_ENTITY_STATUS_MAP.to_be_initiated,
  JOURNEY_ENTITY_STATUS_MAP.initiated,
  JOURNEY_ENTITY_STATUS_MAP.in_progress,
  JOURNEY_ENTITY_STATUS_MAP.completed,
]

export default Factory.extend({

  id(i) {
    return ++i;
  },

  display_id(i) {
    return ++i;
  },

  type() {
    return faker.random.arrayElement(ACTIVITY_TYPES);
  },

  title() {
    return faker.lorem.words(5);
  },

  status() {
    return faker.random.arrayElement(STATUSES);
  },

  is_mandatory() {
    return faker.random.boolean();
  },

  due_date() {
    return faker.date.past().toISOString();
  },

  created_at() {
    return faker.date.past().toISOString();
  },

  updated_at() {
    return faker.date.past().toISOString();
  },

  withTrigger: trait({
    trigger() {
      return {
        "event_type": "activity_completion",
        "activity_id": faker.random.number({ min: 0, max: 1000 }),
        "activity_title": faker.lorem.words(5)
      }
    }
  }),

  withConditions: trait({
    conditions() {
      return {
        "operator": "AND",
        "conditions": [
          {
            "type": "ACTIVITY",
            "activity_id": faker.random.number({ min: 0, max: 1000 }),
            "activity_title": faker.lorem.words(5),
            "key": "status",
            "operator": "includes",
            "value": ["Open", "In progress", "Completed"]
          },
          {
            "type": "PHASE",
            "phase_id": faker.random.number({ min: 0, max: 1000 }),
            "phase_title": faker.lorem.words(5),
            "key": "status",
            "operator": "is",
            "value": "Open"
          },
          {
            "type": "FORM",
            "form_type": "initiator_form",
            "field_name": "level",
            "field_label": "Level",
            "operator": "contains",
            "value": "USA"
          },
          {
            "type": "FORM",
            "form_type": "initiator_form",
            "field_name": "country",
            "field_label": "Country",
            "operator": "doesn't contain",
            "value": "USA"
          },
          {
            "type": "FORM",
            "form_type": "activity_form",
            "field_name": "department",
            "field_label": "Department",
            "operator": "excludes",
            "value": ["HR", "IT"]
          },
          {
            "type": "PHASE",
            "phase_id": faker.random.number({ min: 0, max: 1000 }),
            "phase_title": faker.lorem.words(5),
            "key": "status",
            "operator": "is not",
            "value": "Open"
          }
        ]
      }
    }
  }),

  withEmailData: trait({
    assignee_id() {
      return null;
    },
    type() {
      return ACTIVITY_TYPE_MAP.email;
    },
    data(i) {
      return {
        "title": faker.lorem.words(5),
        "display_id": faker.random.number({ min: 0, max: 1000 }),
        "human_display_id": `TSK-${++i}`,
        "assignee": null,
        "email_from": faker.lorem.words(2),
        "email_to": [`${faker.name.findName()} (${faker.internet.email()})`],
        "email_cc": [`${faker.name.findName()} (${faker.internet.email()})`],
        "email_subject": faker.lorem.words(10),
        "email_body": "&lt;p &gt;Dear Nick,&lt;/p &gt;&lt;p &gt;I hope this email finds you &lt;b &gt;well &lt;/b &gt;.&lt;/p &gt;&lt;p &gt;We need some more details on top of what you already shared with us in order to complete the background verification process.&lt;/p &gt;&lt;p &gt;&lt;i &gt;Kindly help us with the same.&lt;/i &gt;&lt;/p &gt;&lt;p &gt;&lt;i &gt;&lt;br &gt;&lt;/i &gt;&lt;/p &gt;&lt;p &gt;Thank you &lt;/p &gt;&lt;p &gt;Best Regards,&lt;/p &gt;&lt;p &gt;HR Ops &lt;/p &gt;",
        "email_attachments": [
          { "id": 1, "name": "Getting started with freshservice portal.pdf", "size": 10485760, "attachment_url": "/attachments/1/download", "content_type": "application/pdf" },
          { "id": 2, "name": "About Freshworks.pdf", "size": 10485760, "attachment_url": "/attachments/2/download", "content_type": "application/pdf" }
        ]
      }
    }
  }),

  withUninitiatedSRDataAndAssignee: trait({
    type() {
      return ACTIVITY_TYPE_MAP.service_request;
    },
    status() {
      return JOURNEY_ENTITY_STATUS_MAP.to_be_initiated;
    },
    data(i) {
      return {
        "title": faker.lorem.words(5),
        "display_id": faker.random.number({ min: 0, max: 1000 }),
        "human_display_id": `SR-${++i}`
      }
    },
    afterCreate(activity, server) {
      const assignee = server.create('requester');
      const agentGroup = faker.random.arrayElement(AGENT_GROUPS.groups);
      activity.update({
        data: {
          ...activity.data,
          responder: assignee,
          group: { id: agentGroup.id, name: agentGroup.name },
        }
      });
    }
  }),

  withUninitiatedSRDataAndAgentGroup: trait({
    type() {
      return ACTIVITY_TYPE_MAP.service_request;
    },
    status() {
      return JOURNEY_ENTITY_STATUS_MAP.to_be_initiated;
    },
    data(i) {
      return {
        "title": faker.lorem.words(5),
        "display_id": faker.random.number({ min: 0, max: 1000 }),
        "human_display_id": `SR-${++i}`
      }
    },
    afterCreate(activity) {
      const agentGroup = faker.random.arrayElement(AGENT_GROUPS.groups);
      activity.update({
        data: {
          ...activity.data,
          group: { id: agentGroup.id, name: agentGroup.name },
        }
      });
    }
  }),

  withUninitiatedSRDataAndNoAgentGroup: trait({
    type() {
      return ACTIVITY_TYPE_MAP.service_request;
    },
    status() {
      return JOURNEY_ENTITY_STATUS_MAP.to_be_initiated;
    },
    data(i) {
      return {
        "title": faker.lorem.words(5),
        "display_id": faker.random.number({ min: 0, max: 1000 }),
        "human_display_id": `SR-${++i}`
      }
    }
  }),

  withInitiatedSRData: trait({
    type() {
      return ACTIVITY_TYPE_MAP.service_request;
    },
    status() {
      return JOURNEY_ENTITY_STATUS_MAP.in_progress;
    },
    data(i) {
      return {
        "title": faker.lorem.words(5),
        "display_id": faker.random.number({ min: 0, max: 1000 }),
        "human_display_id": `SR-${++i}`
      }
    },
    afterCreate(activity, server) {
      const assignee = server.create('requester');
      const requester = server.create('requester');
      const requestedFor = server.create('requester');
      activity.update({
        data: {
          ...activity.data,
          responder: assignee,
          requester: requester,
          requested_for: requestedFor
        }
      });
    }
  }),

  withPlainTaskData: trait({
    type() {
      return ACTIVITY_TYPE_MAP.task;
    },
    data(i) {
      return {
        "title": faker.lorem.words(5),
        "display_id": faker.random.number({ min: 0, max: 1000 }),
        "human_display_id": `TSK-${++i}`,
        "description": "&lt;p&gt;&lt;b&gt;Instructions:&lt;/b&gt;&lt;/p&gt;&lt;p&gt;&lt;b&gt;&lt;br&gt;&lt;/b&gt;&lt;/p&gt;&lt;ul&gt;&lt;li&gt;&lt;span style=&quot;font-size: 14px; color: var(--color-text-primary);&quot;&gt;Open&amp;nbsp;&lt;/span&gt;&lt;a style=&quot;font-size: 14px;&quot; target=&quot;&quot; href=&quot;http://gmail.com&quot; rel=&quot;noreferrer&quot;&gt;Gmail&lt;/a&gt;&lt;/li&gt;&lt;li&gt;At the top right, click &lt;b&gt;settings &lt;/b&gt;and see all the &lt;i style=&quot;&quot;&gt;&lt;u&gt;settings&lt;/u&gt;.&lt;/i&gt;&lt;/li&gt;&lt;li&gt;In the &quot;Signature&quot; section, add your signature text in the box. If you want, you can format your signature by adding an image or changing the style.&lt;/li&gt;&lt;li&gt;At the bottom of the page, click &lt;b&gt;Save settings&lt;/b&gt;.&lt;/li&gt;&lt;/ul&gt;&lt;p&gt;&lt;/p&gt;&lt;p&gt;&lt;/p&gt;"
      }
    }
  }),

  withFormTaskData: trait({
    type() {
      return ACTIVITY_TYPE_MAP.form;
    },
    data(i) {
      return {
        "title": faker.lorem.words(5),
        "display_id": faker.random.number({ min: 0, max: 1000 }),
        "human_display_id": `TSK-${++i}`,
        "form_id": "b61a0f84-0a89-4acb-9eef-41b912b9c9e4"
      }
    }
  }),

  withApprovalData: trait({
    type() {
      return ACTIVITY_TYPE_MAP.approval;
    },
    data(i) {
      return {
        "title": faker.lorem.words(5),
        "display_id": faker.random.number({ min: 0, max: 1000 }),
        "human_display_id": `APR-${++i}`
      }
    }
  }),

});
