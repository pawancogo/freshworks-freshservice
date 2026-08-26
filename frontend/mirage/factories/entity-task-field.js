import { Factory, trait } from 'ember-cli-mirage';

const generateStatusChoices = () => {
  // Define dynamic choices based on the position
  const dynamicChoices = [
    {
      id: '1',
      type: null,
      value: 'Open',
      position: 1,
      editable: false,
      dependent_ids: {},
      translated_value: 'Open',
      choice_options: { deleted: "false", ola_timer: "true" }
    },
    {
      id: '2',
      type: null,
      value: 'In Progress',
      position: 2,
      editable: false,
      dependent_ids: {},
      translated_value: 'In Progress',
      choice_options: { deleted: "false", ola_timer: "true" }
    },
    {
      id: '3',
      type: null,
      value: 'Completed',
      position: 3,
      editable: false,
      dependent_ids: {},
      translated_value: 'Completed',
      choice_options: { deleted: "false", ola_timer: "true" }
    },
  ];

  // Generate additional custom status choices based on position
  for (let customStatusPosition = 4; customStatusPosition <= 12; customStatusPosition++) {
    dynamicChoices.push({
      id: customStatusPosition.toString(),
      type: null,
      value: `Custom status ${customStatusPosition - 3}`,
      position: customStatusPosition,
      editable: false,
      dependent_ids: {},
      translated_value: `Custom status ${customStatusPosition - 3}`,
      choice_options: { deleted: "false", ola_timer: "true" }
    });
  }

  return dynamicChoices;
}

const generateStatusChoiceHash = () => {
  const dynamicChoicesHash = {};

  for (let customStatusPosition = 1; customStatusPosition <= 12; customStatusPosition++) {
    dynamicChoicesHash[customStatusPosition.toString()] = customStatusPosition <= 3
      ? ['Open', 'In Progress', 'Completed'][customStatusPosition - 1]
      : `Custom status ${customStatusPosition - 3}`;
  }

  return dynamicChoicesHash;
}

export default Factory.extend({
  default(i) {
    return i >= 0 && i <= 9;
  },
  position(i) {
    return i + 1;
  },
  deleted: false,
  required: false,
  visible: true,
  placeholder: "",
  column_name: null,

  name(i) {
    const names = [
      'title',
      'description',
      'group_id',
      'owner_id',
      'notify_before',
      'status',
      'due_date',
      'planned_start_date',
      'planned_end_date',
      'planned_effort',
      'cf_customdate',
      'cf_customtext',
    ];
    return names[i % 12];
  },

  label(i) {
    const labels = [
      'Title',
      'Note',
      'Group',
      'Assign To',
      'Notify Before',
      'Status',
      'Due Date',
      'Planned Start Date',
      'Planned End Date',
      'Planned Effort',
      'CustomDate',
      'CustomText',
    ];
    return labels[i % 12];
  },

  type(i) {
    // These types are form field types. For Further Usage can check in this file (frontend/constants/common/custom-field-map.js)
    const types = [1001, 1008, 1003, 1003, 1003, 1003, 1003, 1018, 1018, 1018, 1001, 1001];
    return types[i % 12];
  },

  dom_type(i) {
    const domTypes = [
      'text',
      'paragraph',
      'dropdown',
      'dropdown',
      'dropdown',
      'dropdown',
      'date',
      'date',
      'date',
      'text',
      'date',
      'text',
    ];
    return domTypes[i % 12];
  },

  // Custom trait for field_options
  withDefaultValues: trait({
    field_options: {
      required_for_create: "false",
      required_for_closure: "false"
    },
    choices: [],
    choices_hash: []
  }),

  withReqForCreateAndClosure: trait({
    field_options: {
      required_for_create: "true",
      required_for_closure: "true"
    },
  }),

  withReqForCreateFieldOption: trait({
    field_options: {
      required_for_create: "true",
      required_for_closure: "false"
    },
  }),

  withReqForClosureOption: trait({
    field_options: {
      required_for_create: "false",
      required_for_closure: "true"
    },
  }),

  withStatusChoices: trait({
    choices: generateStatusChoices()
  }),

  withStatusChoiceHash: trait({
    choices_hash: generateStatusChoiceHash()
  })
});
