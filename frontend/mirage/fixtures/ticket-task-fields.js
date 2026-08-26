
export default [{
    "id": "5b125be65f2eb0eff555b7622a99170f1982",
    "name": "title",
    "default": true,
    "position": 1,
    "deleted": false,
    "required": false,
    "visible": true,
    "label": "Title",
    "placeholder": "",
    "type": 1001,
    "fields": [],
    "field_options": {
        "required_for_create": "true",
        "required_for_closure": "true"
    },
    "dom_type": "text",
    "column_name": null,
    "choices": [],
    "choices_hash": {}
}, {
    "id": "cd6f3cd9f61cfca3422d02a967d445a94cb1",
    "name": "description",
    "default": true,
    "position": 2,
    "deleted": false,
    "required": false,
    "visible": true,
    "label": "Note",
    "placeholder": "",
    "type": 1008,
    "fields": [],
    "field_options": {
        "required_for_create": "false",
        "required_for_closure": "false"
    },
    "dom_type": "paragraph",
    "column_name": null,
    "choices": [],
    "choices_hash": {}
}, {
    "id": "14c497367cdb4900fbfbaa879de23dc47165",
    "name": "group_id",
    "default": true,
    "position": 3,
    "deleted": false,
    "required": false,
    "visible": true,
    "label": "Group",
    "placeholder": "",
    "type": 1003,
    "fields": [],
    "field_options": {
        "required_for_create": "false",
        "required_for_closure": "false"
    },
    "dom_type": "dropdown",
    "column_name": null,
    "choices": [],
    "choices_hash": {}
}, {
    "id": "2940e683b235b538579d6a496fcc0e4a7553",
    "name": "owner_id",
    "default": true,
    "position": 4,
    "deleted": false,
    "required": false,
    "visible": true,
    "label": "Assign To",
    "placeholder": "",
    "type": 1003,
    "fields": [],
    "field_options": {
        "required_for_create": "false",
        "required_for_closure": "false"
    },
    "dom_type": "dropdown",
    "column_name": null,
    "choices": [],
    "choices_hash": {}
}, {
    "id": "4bb539e404d25148c23871a47447248cc0aa",
    "name": "notify_before",
    "default": true,
    "position": 5,
    "deleted": false,
    "required": false,
    "visible": true,
    "label": "Notify Before",
    "placeholder": "",
    "type": 1003,
    "fields": [],
    "field_options": {
        "required_for_create": "false",
        "required_for_closure": "false"
    },
    "dom_type": "dropdown",
    "column_name": null,
    "choices": [{
        "id": "0",
        "type": null,
        "value": "Never",
        "position": 1,
        "editable": false,
        "dependent_ids": {},
    }, {
        "id": "900",
        "type": null,
        "value": "15 Minutes",
        "position": 2,
        "editable": false,
        "dependent_ids": {},
    }, {
        "id": "1800",
        "type": null,
        "value": "30 Minutes",
        "position": 3,
        "editable": false,
        "dependent_ids": {},
    }, {
        "id": "2700",
        "type": null,
        "value": "45 Minutes",
        "position": 4,
        "editable": false,
        "dependent_ids": {},
    }, {
        "id": "3600",
        "type": null,
        "value": "1 Hour",
        "position": 5,
        "editable": false,
        "dependent_ids": {},
    }, {
        "id": "7200",
        "type": null,
        "value": "2 Hours",
        "position": 6,
        "editable": false,
        "dependent_ids": {},
    }],
    "choices_hash": {
        "0": "Never",
        "900": "15 Minutes",
        "1800": "30 Minutes",
        "2700": "45 Minutes",
        "3600": "1 Hour",
        "7200": "2 Hours"
    }
}, {
    "id": "c759b6f3c551db12257286fa7e38d39b0285",
    "name": "status",
    "default": true,
    "position": 6,
    "deleted": false,
    "required": false,
    "visible": true,
    "label": "Status",
    "placeholder": "",
    "type": 1003,
    "fields": [],
    "field_options": {
        "required_for_create": "false",
        "required_for_closure": "false"
    },
    "dom_type": "dropdown",
    "column_name": null,
    "choices": [{
        "id": "1",
        "type": null,
        "value": "Open",
        "position": 1,
        "editable": false,
        "dependent_ids": {},
        "translated_value": "Open",
        "choice_options": {
            "ola_timer": "true",
            "deleted": "false"
        }
    }, {
        "id": "2",
        "type": null,
        "value": "In Progress",
        "position": 2,
        "editable": false,
        "dependent_ids": {},
        "translated_value": "In Progress",
        "choice_options": {
            "ola_timer": "true",
            "deleted": "false"
        }
    }, {
        "id": "3",
        "type": null,
        "value": "Completed",
        "position": 3,
        "editable": false,
        "dependent_ids": {},
        "translated_value": "Completed",
        "choice_options": {
            "ola_timer": "false",
            "deleted": "false"
        }
    }],
    "choices_hash": {
        "1": "Open",
        "2": "In Progress",
        "3": "Completed"
    }
}, {
    "id": "f5b3dab9f646fd76b769582d2452e329cc32",
    "name": "due_date",
    "default": true,
    "position": 7,
    "deleted": false,
    "required": false,
    "visible": true,
    "label": "Due Date",
    "placeholder": "",
    "type": 1018,
    "fields": [],
    "field_options": {
        "required_for_create": "false",
        "required_for_closure": "false"
    },
    "dom_type": "date",
    "column_name": null,
    "choices": [],
    "choices_hash": {}
}, {
  "id": "0a0119d236e69b7f0c305e03824a3635b73f",
  "name": "planned_start_date",
  "default": true,
  "position": 9,
  "deleted": false,
  "required": false,
  "visible": true,
  "label": "Planned Start Date",
  "placeholder": "Planned Start Date",
  "type": 1018,
  "fields": [],
  "field_options": {
    "required_for_create": "false",
    "required_for_closure": "false"
  },
  "dom_type": "date",
  "column_name": null,
  "choices": [],
  "choices_hash": {}
},
{
  "id": "5f0b01ba7fdc99e748113046104047d29003",
  "name": "planned_end_date",
  "default": true,
  "position": 11,
  "deleted": false,
  "required": false,
  "visible": true,
  "label": "Planned End Date",
  "placeholder": "Planned End Date",
  "type": 1018,
  "fields": [],
  "field_options": {
    "required_for_create": "false",
    "required_for_closure": "false"
  },
  "dom_type": "date",
  "column_name": null,
  "choices": [],
  "choices_hash": {}
},
{
  "id": "c0c2d7f34f89df82d4f760eae27ccecea5d3",
  "name": "planned_effort",
  "default": true,
  "position": 12,
  "deleted": false,
  "required": false,
  "visible": true,
  "label": "Planned Effort",
  "placeholder": "Planned Effort",
  "type": 1001,
  "fields": [
    
  ],
  "field_options": {
    "required_for_create": "false",
    "required_for_closure": "false"
  },
  "dom_type": "text",
  "column_name": null,
  "choices": [],
  "choices_hash": {}
},
{
  "id": "d68e9552-5ab8-4ff1-a902-a25c08706b1d",
  "name": "cf_customdate",
  "default": false,
  "position": 8,
  "deleted": false,
  "required": false,
  "visible": true,
  "label": "CustomDate",
  "placeholder": "CustomDate",
  "type": 1018,
  "fields": [
    
  ],
  "field_options": {
    "pdf": "true",
    "date_only": "true",
    "required_for_create": "false",
    "visible_in_portal": "true",
    "required_for_closure": "false",
    "visible_in_public": "false"
  },
  "dom_type": "date",
  "column_name": "gf_date01",
  "choices": [
    
  ]
},
{
  "id": "97bcbeb8-7520-4638-8ab4-c131e54ca539",
  "name": "cf_customtext",
  "default": false,
  "position": 8,
  "deleted": false,
  "required": false,
  "visible": false,
  "hidden": true,
  "label": "CustomText",
  "placeholder": "CustomText",
  "type": 1001,
  "fields": [
    
  ],
  "field_options": {
    "pdf": "true",
    "required_for_create": "false",
    "visible_in_portal": "true",
    "required_for_closure": "false",
    "visible_in_public": "false"
  },
  "dom_type": "text",
  "column_name": "gf_blob01",
  "choices": [
    
  ]
},
{
  "id": "cf-input-text-001",
  "name": "cf_input_text",
  "default": false,
  "position": 30,
  "deleted": false,
  "required": false,
  "visible": true,
  "label": "Input Text",
  "placeholder": "Input Text",
  "type": 1001,
  "fields": [],
  "field_options": {
    "required_for_create": "false",
    "required_for_closure": "false"
  },
  "dom_type": "text",
  "choices": [],
  "choices_hash": {}
},
{
  "id": "cf-input-num-a-001",
  "name": "cf_input_num_a",
  "default": false,
  "position": 31,
  "deleted": false,
  "required": false,
  "visible": true,
  "label": "Input Number A",
  "placeholder": "Input Number A",
  "type": 1004,
  "fields": [],
  "field_options": {
    "required_for_create": "false",
    "required_for_closure": "false"
  },
  "dom_type": "text",
  "choices": [],
  "choices_hash": {}
},
{
  "id": "cf-input-num-b-001",
  "name": "cf_input_num_b",
  "default": false,
  "position": 32,
  "deleted": false,
  "required": false,
  "visible": true,
  "label": "Input Number B",
  "placeholder": "Input Number B",
  "type": 1004,
  "fields": [],
  "field_options": {
    "required_for_create": "false",
    "required_for_closure": "false"
  },
  "dom_type": "text",
  "choices": [],
  "choices_hash": {}
},
{
  "id": "cf-input-date-001",
  "name": "cf_input_date",
  "default": false,
  "position": 33,
  "deleted": false,
  "required": false,
  "visible": true,
  "label": "Input Date",
  "placeholder": "Input Date",
  "type": 1018,
  "fields": [],
  "field_options": {
    "date_only": "true",
    "required_for_create": "false",
    "required_for_closure": "false"
  },
  "dom_type": "date",
  "choices": [],
  "choices_hash": {}
},
{
  "id": "cf-formula-string-001",
  "name": "cf_formula_string",
  "default": false,
  "position": 34,
  "deleted": false,
  "required": false,
  "visible": true,
  "label": "Formula String",
  "placeholder": "Formula String",
  "type": 1001,
  "fields": [],
  "field_options": {
    "formula": "true",
    "expr": "concat('Result: ', {{cf_input_text}})",
    "expression_details": {
      "ui_expr": "concat('Result: ', {{cf_input_text}})",
      "other_entity_fields": { "item": [] },
      "form_fields": ["cf_input_text"]
    },
    "required_for_create": "false",
    "required_for_closure": "false"
  },
  "dom_type": "text",
  "choices": [],
  "choices_hash": {}
},
{
  "id": "cf-formula-decimal-001",
  "name": "cf_formula_decimal",
  "default": false,
  "position": 35,
  "deleted": false,
  "required": false,
  "visible": true,
  "label": "Formula Decimal",
  "placeholder": "Formula Decimal",
  "type": 1010,
  "fields": [],
  "field_options": {
    "formula": "true",
    "expr": "({{cf_input_num_a}}/{{cf_input_num_b}})",
    "expression_details": {
      "ui_expr": "({{cf_input_num_a}}/{{cf_input_num_b}})",
      "other_entity_fields": { "item": [] },
      "form_fields": ["cf_input_num_a", "cf_input_num_b"]
    },
    "required_for_create": "false",
    "required_for_closure": "false"
  },
  "dom_type": "text",
  "choices": [],
  "choices_hash": {}
},
{
  "id": "cf-formula-boolean-001",
  "name": "cf_formula_boolean",
  "default": false,
  "position": 36,
  "deleted": false,
  "required": false,
  "visible": true,
  "label": "Formula Boolean",
  "placeholder": "Formula Boolean",
  "type": 1006,
  "fields": [],
  "field_options": {
    "formula": "true",
    "expr": "if({{cf_input_num_a}}, true, false)",
    "expression_details": {
      "ui_expr": "if({{cf_input_num_a}}, true, false)",
      "other_entity_fields": { "item": [] },
      "form_fields": ["cf_input_num_a"]
    },
    "required_for_create": "false",
    "required_for_closure": "false"
  },
  "dom_type": "checkbox",
  "choices": [],
  "choices_hash": {}
},
{
  "id": "cf-formula-date-001",
  "name": "cf_formula_date",
  "default": false,
  "position": 37,
  "deleted": false,
  "required": false,
  "visible": true,
  "label": "Formula Date",
  "placeholder": "Formula Date",
  "type": 1018,
  "fields": [],
  "field_options": {
    "formula": "true",
    "date_only": "true",
    "expr": "addDays({{cf_input_date}}, 7)",
    "expression_details": {
      "ui_expr": "addDays({{cf_input_date}}, 7)",
      "other_entity_fields": { "item": [] },
      "form_fields": ["cf_input_date"]
    },
    "required_for_create": "false",
    "required_for_closure": "false"
  },
  "dom_type": "date",
  "choices": [],
  "choices_hash": {}
},
{
  "id": "cf-formula-datetime-001",
  "name": "cf_formula_datetime",
  "default": false,
  "position": 38,
  "deleted": false,
  "required": false,
  "visible": true,
  "label": "Formula DateTime",
  "placeholder": "Formula DateTime",
  "type": 1007,
  "fields": [],
  "field_options": {
    "formula": "true",
    "expr": "addDays({{cf_input_date}}, 1)",
    "expression_details": {
      "ui_expr": "addDays({{cf_input_date}}, 1)",
      "other_entity_fields": { "item": [] },
      "form_fields": ["cf_input_date"]
    },
    "required_for_create": "false",
    "required_for_closure": "false"
  },
  "dom_type": "date",
  "choices": [],
  "choices_hash": {}
}]