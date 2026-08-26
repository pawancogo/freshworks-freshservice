import { Factory } from 'ember-cli-mirage';
import faker from 'faker';
import LOCATIONS from "freshservice/mirage/fixtures/locations";
import { JOURNEY_TYPES_FLAT } from "freshservice/mirage/fixtures/journey-types";
import { JOURNEY_ENTITY_STATUS_MAP } from 'freshservice/constants/module-journeys';

const STATUSES = [JOURNEY_ENTITY_STATUS_MAP.in_progress];

export default Factory.extend({

  id(i) {
    return ++i;
  },

  journey_config_id() {
    return 1;
  },

  human_display_id(i) {
    return `JNY-${++i}`;
  },

  status() {
    return faker.random.arrayElement(STATUSES);
  },

  display_id(i) {
    return ++i;
  },

  created_at() {
    return faker.date.past().toISOString();
  },

  title() {
    return faker.lorem.words(5);
  },

  is_service_request() {
    return faker.random.boolean();
  },

  journey_type_id() {
    return JOURNEY_TYPES_FLAT.map(type => type.journey_type_id)[Math.floor(Math.random() * JOURNEY_TYPES_FLAT.length)];
  },

  initiator_data() {
    return {
      custom_fields: {
        "cf_level_2": "subcategory 2_4",
        "cf_level_3": "item 2_6",
        "dynamic_checkbox": true,
        "cf_dynamic_text": faker.lorem.words(5),
        "cf_dynamic_dd": "4d075a84-cb31-414a-bf4c-0be8ef50d3a4",
        "dynamic_level_1": "0e293b72-48e3-4afc-8b2d-3ddb43b5b71a",
        "cd_08_dynamic_level_2": "f503bd56-7595-44de-806e-c641f1e22fcb",
        "cf_single_line_text2": faker.lorem.words(5),
        "cf_dd_with_nested_dynamic_section": "39e475a9-498f-4146-ba46-8b13c04f2ewe",
        "nested_dynamic_level_1": "0e293b72-48e3-4afc-8b2d-3ddb43b5b71b",
        "cd_08_dynamic_nested_level_2": "843f1228-91fc-491b-b43b-80916baf9ef2",
        "cd_07_dynamic_nested_level_3": "9f1d3acb-43ce-4352-aa1b-00242d8a7822",
        "cf_paragraph": faker.lorem.sentence(10),
        "cf_checkbox": true,
        "cf_number": faker.random.number({ min: 0, max: 1000 }).toString(),
        "cf_decimal": faker.finance.amount(10, 1000, 2).toString(),
        "cf_dropdown_with_custom_choices": "9cffbf4d-f145-4f00-ba6f-29ad7235e2b0",
        "msf_multi_dropdown_with_custom_choices": [
          "2149b6a3-53b8-4152-9d7c-bad2977c1a11",
          "7621213d-18e2-4f4a-b034-c0a92d48131b"
        ],
        "cf_only_date_field": "2025-01-29",
        "cf_date_with_time": "2025-01-28T00:00:00+05:30",
        "cf_level_1": "category 1_0",
        "cf_url": faker.internet.url(),
        "cf_dd_with_dynamic_section": "39e475a9-498f-4146-ba46-8b13c04f2eed",
        "cf_single_line_text3": faker.lorem.words(5),
        "cf_radio": "0ccdda97-dc6f-4acd-863b-47de96d7ab52",
        "cf_email": faker.internet.email(),
        "data_source_dropdown_location": faker.random.arrayElement(LOCATIONS),
        "data_source_departments": null,
        "data_source_requesters": null,
        "data_source_agents": null,
        "data_source_assets": null,
        "cf_attachment": [
          {
            attachable_type: 'JourneyRequest',
            canonical_path: `/helpdesk/attachments/${faker.random.number()}`,
            canonical_url: faker.internet.url(),
            has_access: true,
            id: faker.random.number(),
            name: `${faker.random.word()}.png`,
            size: faker.random.number(),
            parent_id: faker.random.number(),
          },
          {
            attachable_type: 'JourneyRequest',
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
    };
  },

  afterCreate(request, server) {
    const department = server.create('department');
    const requester = server.create('requester');
    const agent = server.create('agent');
    const asset = server.create('asset');

    request.update({
      initiator_data: {
        ...request.initiator_data,
        request_for: requester,
        custom_fields: {
          ...request.initiator_data.custom_fields,
          data_source_departments: department,
          data_source_requesters: requester,
          data_source_agents: [agent],
          data_source_assets: asset,
        },
      },
    });
  }

})
