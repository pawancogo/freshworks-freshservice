export default [
  {
    "id": 1,
    "created_at": "2021-12-08T14:40:41+05:30",
    "updated_at": "2021-12-08T14:40:48+05:30",
    "name": "ember br rule",
    "module_type": "ticket",
    "item_id": 999,
    "user_type": "both",
    "form_type": "both",
    "state": "active",
    "rule_type": "client_side",
    "description": "",
    "condition_data":
    {
      "all": [
        {
          "name": "first_name",
          "value": "sample",
          "operator": "does_not_contain",
          "field_type": "default_first_name",
          "evaluate_on": "requester"
        },
        {
          "name": "quantity",
          "value": "10",
          "operator": "less_than",
          "field_type": "quantity",
          "evaluate_on": "service_request"
        },
        {
          "name": "email",
          "operator": "is_not",
          "value": "test",
          "field_type": "default_email",
          "evaluate_on": "requested_for"
        }
      ]
    },
    "action_data": {
      "action": [{
        "name": [ "attachment_ids" ],
        "property": "hide"
      },
      {
        "name": ["customField.cf_custom_category"],
        "values": [{
          "display_id": "category 2_8",
          "nested_options": [{
            "display_id": "subcategory 1_9",
            "nested_options": [{
              "display_id": "item 1_10",
              "nested_options": null
            }, {
              "display_id": "item 2_11",
              "nested_options": null
            }]
          }]
        }],
        "property": "populate",
        "nested_levels": ["customField.cd_03_custom_sub_category", "customField.cd_02_custom_category_item"]
      },
      {
        "name": ["customField.cf_custom_department_lookup"],
        "values": [2, 4],
        "property": "populate",
        "data_source": "departments"
      },
      {
        "name": ["customField.cf_custom_dropdown"],
        "values": ["d3370421-ea6a-4e08-90e2-9ecb62721547", "c2efb4a8-8f65-460d-934b-ac06eebe5679"],
        "property": "remove"
      },
      {
        "name": ["customField.cf_custom_dropdown"],
        "values": ["9f806b75-761e-4133-8056-ded4a12ef6d6", "d3370421-ea6a-4e08-90e2-9ecb62721547", "c2efb4a8-8f65-460d-934b-ac06eebe5679"],
        "property": "populate"
      },
      {
        "name": ["customField.cf_br_color"],
        "property": "unmandate"
      },
      {
        "name": ["customField.cf_custom_dropdown"],
        "property": "hide"
      },
      {
        "name": ["bundleitem_13"],
        "property": "hide"
      }]
    },
    "is_reversible": true,
    "is_validation": false
  },
  {
    "id": 2,
    "created_at": "2022-11-22T09:10:26+03:00",
    "updated_at": "2022-11-22T09:10:26+03:00",
    "name": "If Quantity is more than 5 mandate attachments",
    "module_type": "service_request",
    "item_id": 12,
    "user_type": "agent",
    "form_type": "new_form",
    "state": "active",
    "rule_type": "client_side",
    "description": "",
    "condition_data": {
      "all": [
        {
          "name": "quantity",
          "value": "5",
          "operator": "greater_than",
          "field_type": "quantity",
          "evaluate_on": "service_request"
        }
      ]
    },
    "action_data": {
      "action": [
        {
          "name": [
            "attachment_ids"
          ],
          "property": "mandate"
        }
      ]
    },
    "is_reversible": true,
    "is_validation": false
  },
  {
    "id": 27000007885,
    "created_at": "2023-01-11T08:46:30+03:00",
    "updated_at": "2023-01-17T08:48:28+03:00",
    "name": "BR Rule 1 - multiple field condition || mandate attachment",
    "module_type": "service_request",
    "item_id": 500,
    "user_type": "agent",
    "form_type": "new_form",
    "state": "active",
    "rule_type": "client_side",
    "description": "",
    "condition_data": {
      "all": [
        {
          "name": "cost",
          "value": "400",
          "operator": "is",
          "field_type": "cost",
          "evaluate_on": "service_request"
        },
        {
          "name": "customField.cf_custom_text_field",
          "value": "test",
          "operator": "does_not_contain",
          "field_type": "custom_text",
          "evaluate_on": "service_request"
        },
        {
          "name": "customField.cf_custom_paragraph_field",
          "value": "description",
          "operator": "contains",
          "field_type": "custom_paragraph",
          "evaluate_on": "service_request"
        },
        {
          "name": "customField.cf_custom_checkbox_field",
          "operator": "not_selected",
          "field_type": "custom_checkbox",
          "evaluate_on": "service_request"
        },
        {
          "name": "customField.cf_custom_number_field",
          "value": "10",
          "operator": "less_than_or_eql",
          "field_type": "custom_number",
          "evaluate_on": "service_request"
        },
        {
          "name": "customField.cf_custom_dropdown_field_with_choices",
          "value": [
            "First Choice"
          ],
          "operator": "includes",
          "field_type": "custom_dropdown",
          "evaluate_on": "service_request"
        },
        {
          "name": "customField.cf_custom_dropdown_field_with_locations_lookup",
          "getter": "lookup_field",
          "operator": "is_empty",
          "field_type": "custom_lookup_bigint",
          "data_source": "locations",
          "evaluate_on": "service_request"
        },
        {
          "name": "customField.custom_multi_dropdown_field_with_choices",
          "getter": "multi_select_field",
          "operator": "is_not_empty",
          "field_type": "custom_multi_select_dropdown",
          "column_name": "msf_ri_01",
          "evaluate_on": "service_request"
        },
        {
          "name": "customField.cf_custom_date_amp_time_field",
          "value": [
            "25 Jan, 2023",
            "28 Jan, 2023"
          ],
          "operator": "is_in_the_range",
          "field_type": "custom_date",
          "evaluate_on": "service_request"
        },
        {
          "name": "customField.cf_country",
          "value": [
            "Australia"
          ],
          "operator": "does_not_include",
          "field_type": "nested_field",
          "evaluate_on": "service_request"
        },
        {
          "name": "customField.cd_04_state",
          "value": "Tamil Nadu",
          "operator": "is",
          "field_type": "custom_dropdown",
          "evaluate_on": "service_request"
        },
        {
          "name": "customField.cf_custom_decimal_field",
          "value": "2.5",
          "operator": "greater_than_or_eql",
          "field_type": "custom_decimal",
          "evaluate_on": "service_request"
        },
        {
          "name": "customField.cf_custom_url_field",
          "value": "com",
          "operator": "ends_with",
          "field_type": "custom_url",
          "evaluate_on": "service_request"
        },
        {
          "name": "quantity",
          "value": "3",
          "operator": "greater_than",
          "field_type": "quantity",
          "evaluate_on": "service_request"
        }
      ]
    },
    "action_data": {
      "action": [
        {
          "name": [
            "attachment_ids"
          ],
          "property": "mandate"
        }
      ]
    },
    "is_reversible": true,
    "is_validation": false
  },
  {
    "id": 27000007885,
    "created_at": "2023-01-11T08:46:30+03:00",
    "updated_at": "2023-01-17T08:48:28+03:00",
    "name": "BR Rule 1 - multiple field condition || mandate attachment",
    "module_type": "service_request",
    "item_id": 500,
    "user_type": "agent",
    "form_type": "new_form",
    "state": "active",
    "rule_type": "client_side",
    "description": "",
    "condition_data": {
      "all": [
        {
          "name": "cost",
          "value": "400",
          "operator": "is",
          "field_type": "cost",
          "evaluate_on": "service_request"
        },
        {
          "name": "customField.cf_custom_text_field",
          "value": "test",
          "operator": "does_not_contain",
          "field_type": "custom_text",
          "evaluate_on": "service_request"
        },
        {
          "name": "customField.cf_custom_paragraph_field",
          "value": "description",
          "operator": "contains",
          "field_type": "custom_paragraph",
          "evaluate_on": "service_request"
        },
        {
          "name": "customField.cf_custom_checkbox_field",
          "operator": "not_selected",
          "field_type": "custom_checkbox",
          "evaluate_on": "service_request"
        },
        {
          "name": "customField.cf_custom_number_field",
          "value": "10",
          "operator": "less_than_or_eql",
          "field_type": "custom_number",
          "evaluate_on": "service_request"
        },
        {
          "name": "customField.cf_custom_dropdown_field_with_choices",
          "value": [
            "First Choice"
          ],
          "operator": "includes",
          "field_type": "custom_dropdown",
          "evaluate_on": "service_request"
        },
        {
          "name": "customField.cf_custom_dropdown_field_with_locations_lookup",
          "getter": "lookup_field",
          "operator": "is_empty",
          "field_type": "custom_lookup_bigint",
          "data_source": "locations",
          "evaluate_on": "service_request"
        },
        {
          "name": "customField.custom_multi_dropdown_field_with_choices",
          "getter": "multi_select_field",
          "operator": "is_not_empty",
          "field_type": "custom_multi_select_dropdown",
          "column_name": "msf_ri_01",
          "evaluate_on": "service_request"
        },
        {
          "name": "customField.cf_custom_date_amp_time_field",
          "value": [
            "25 Jan, 2023",
            "28 Jan, 2023"
          ],
          "operator": "is_in_the_range",
          "field_type": "custom_date",
          "evaluate_on": "service_request"
        },
        {
          "name": "customField.cf_country",
          "value": [
            "Australia"
          ],
          "operator": "does_not_include",
          "field_type": "nested_field",
          "evaluate_on": "service_request"
        },
        {
          "name": "customField.cd_04_state",
          "value": "Tamil Nadu",
          "operator": "is",
          "field_type": "custom_dropdown",
          "evaluate_on": "service_request"
        },
        {
          "name": "customField.cf_custom_decimal_field",
          "value": "2.5",
          "operator": "greater_than_or_eql",
          "field_type": "custom_decimal",
          "evaluate_on": "service_request"
        },
        {
          "name": "customField.cf_custom_url_field",
          "value": "com",
          "operator": "ends_with",
          "field_type": "custom_url",
          "evaluate_on": "service_request"
        },
        {
          "name": "quantity",
          "value": "3",
          "operator": "greater_than",
          "field_type": "quantity",
          "evaluate_on": "service_request"
        }
      ]
    },
    "action_data": {
      "action": [
        {
          "name": [
            "attachment_ids"
          ],
          "property": "mandate"
        }
      ]
    },
    "is_reversible": false,
    "is_validation": false
  },
  {
    "id": 27000007886,
    "created_at": "2023-01-11T08:56:53+03:00",
    "updated_at": "2023-01-17T12:46:07+03:00",
    "name": "BR Rule 2 - url 'starts with' & 'date is not x days away' rule || disable nested fields",
    "module_type": "service_request",
    "item_id": 500,
    "user_type": "agent",
    "form_type": "new_form",
    "state": "active",
    "rule_type": "client_side",
    "description": "",
    "condition_data": {
      "all": [
        {
          "name": "customField.cf_custom_url_field",
          "value": "www",
          "operator": "starts_with",
          "field_type": "custom_url",
          "evaluate_on": "service_request"
        },
        {
          "name": "customField.cf_custom_date_amp_time_field",
          "value": "10",
          "operator": "not_atleast_away",
          "field_type": "custom_date",
          "evaluate_on": "service_request"
        }
      ]
    },
    "action_data": {
      "action": [
        {
          "name": [
            "customField.cf_country"
          ],
          "property": "disable"
        }
      ]
    },
    "is_reversible": true,
    "is_validation": false
  },
  {
    "id": 27000007886,
    "created_at": "2023-01-11T08:56:53+03:00",
    "updated_at": "2023-01-17T12:46:07+03:00",
    "name": "BR Rule 2 - url 'starts with' & 'date is not x days away' rule || disable nested fields",
    "module_type": "service_request",
    "item_id": 500,
    "user_type": "agent",
    "form_type": "new_form",
    "state": "active",
    "rule_type": "client_side",
    "description": "",
    "condition_data": {
      "all": [
        {
          "name": "customField.cf_custom_url_field",
          "value": "www",
          "operator": "starts_with",
          "field_type": "custom_url",
          "evaluate_on": "service_request"
        },
        {
          "name": "customField.cf_custom_date_amp_time_field",
          "value": "10",
          "operator": "not_atleast_away",
          "field_type": "custom_date",
          "evaluate_on": "service_request"
        }
      ]
    },
    "action_data": {
      "action": [
        {
          "name": [
            "customField.cf_country"
          ],
          "property": "disable"
        }
      ]
    },
    "is_reversible": false,
    "is_validation": false
  },
  {
    "id": 27000007887,
    "created_at": "2023-01-11T08:59:09+03:00",
    "updated_at": "2023-03-21T08:31:04+03:00",
    "name": "BR Rule 3 - Date 'is' || hiding multiple fields",
    "module_type": "service_request",
    "item_id": 500,
    "user_type": "agent",
    "form_type": "new_form",
    "state": "active",
    "rule_type": "client_side",
    "description": "",
    "condition_data": {
      "all": [
        {
          "name": "customField.cf_custom_date_amp_time_field",
          "value": "1 Jan, 2023",
          "operator": "is",
          "field_type": "custom_date",
          "evaluate_on": "service_request"
        }
      ]
    },
    "action_data": {
      "action": [
        {
          "name": [
            "customField.cf_custom_text_field",
            "customField.cf_custom_paragraph_field",
            "customField.cf_custom_checkbox_field",
            "customField.cf_custom_number_field",
            "customField.cf_custom_dropdown_field_with_choices",
            "customField.cf_custom_dropdown_field_with_locations_lookup",
            "customField.custom_multi_dropdown_field_with_choices",
            "customField.cf_custom_decimal_field",
            "customField.cf_custom_url_field",
            "customField.cf_custom_content_field",
            "attachment_ids",
            "customField.cf_custom_mandatory_text_field",
            "customField.cf_custom_mandatory_date_time_field",
            "customField.cf_country",
            "customField.cf_dynamic_section_paragraph_field_1",
            "customField.cf_dynamic_section_checkbox_field_1",
            "customField.cf_dynamic_section_date_only_field_1",
            "customField.cf_dynamic_section_date_amp_time_field_1"
          ],
          "property": "hide"
        }
      ]
    },
    "is_reversible": true,
    "is_validation": false
  },
  {
    "id": 27000007887,
    "created_at": "2023-01-11T08:59:09+03:00",
    "updated_at": "2023-03-21T08:31:04+03:00",
    "name": "BR Rule 3 - Date 'is' || hiding multiple fields",
    "module_type": "service_request",
    "item_id": 500,
    "user_type": "agent",
    "form_type": "new_form",
    "state": "active",
    "rule_type": "client_side",
    "description": "",
    "condition_data": {
      "all": [
        {
          "name": "customField.cf_custom_date_amp_time_field",
          "value": "1 Jan, 2023",
          "operator": "is",
          "field_type": "custom_date",
          "evaluate_on": "service_request"
        }
      ]
    },
    "action_data": {
      "action": [
        {
          "name": [
            "customField.cf_custom_text_field",
            "customField.cf_custom_paragraph_field",
            "customField.cf_custom_checkbox_field",
            "customField.cf_custom_number_field",
            "customField.cf_custom_dropdown_field_with_choices",
            "customField.cf_custom_dropdown_field_with_locations_lookup",
            "customField.custom_multi_dropdown_field_with_choices",
            "customField.cf_custom_decimal_field",
            "customField.cf_custom_url_field",
            "customField.cf_custom_content_field",
            "attachment_ids",
            "customField.cf_custom_mandatory_text_field",
            "customField.cf_custom_mandatory_date_time_field",
            "customField.cf_country",
            "customField.cf_dynamic_section_paragraph_field_1",
            "customField.cf_dynamic_section_checkbox_field_1",
            "customField.cf_dynamic_section_date_only_field_1",
            "customField.cf_dynamic_section_date_amp_time_field_1"
          ],
          "property": "hide"
        }
      ]
    },
    "is_reversible": false,
    "is_validation": false
  },
  {
    "id": 27000007890,
    "created_at": "2023-01-11T09:05:41+03:00",
    "updated_at": "2023-02-07T13:51:39+03:00",
    "name": "BR Rule 4 - Multiple Rules on Req & Req_for fields || remove options action",
    "module_type": "service_request",
    "item_id": 500,
    "user_type": "agent",
    "form_type": "new_form",
    "state": "active",
    "rule_type": "client_side",
    "description": "",
    "condition_data": {
      "all": [
        {
          "name": "first_name",
          "value": "test",
          "operator": "does_not_contain",
          "field_type": "default_first_name",
          "evaluate_on": "requester"
        },
        {
          "name": "email",
          "value": "com",
          "operator": "ends_with",
          "field_type": "default_email",
          "evaluate_on": "requester"
        },
        {
          "name": "vip_user",
          "operator": "selected",
          "field_type": "custom_checkbox",
          "evaluate_on": "requested_for"
        }
      ]
    },
    "action_data": {
      "action": [
        {
          "name": [
            "customField.cf_custom_dropdown_field_with_choices"
          ],
          "values": [
            "3f30c1f7-e86f-4a72-a112-c9bae31eacdd",
            "c5005e35-1e9a-462e-8067-2826d8392efe"
          ],
          "property": "remove"
        }
      ]
    },
    "is_reversible": true,
    "is_validation": false
  },
  {
    "id": 27000007890,
    "created_at": "2023-01-11T09:05:41+03:00",
    "updated_at": "2023-02-07T13:51:39+03:00",
    "name": "BR Rule 4 - Multiple Rules on Req & Req_for fields || remove options action",
    "module_type": "service_request",
    "item_id": 4,
    "user_type": "agent",
    "form_type": "new_form",
    "state": "active",
    "rule_type": "client_side",
    "description": "",
    "condition_data": {
      "all": [
        {
          "name": "first_name",
          "value": "test",
          "operator": "does_not_contain",
          "field_type": "default_first_name",
          "evaluate_on": "requester"
        },
        {
          "name": "email",
          "value": "com",
          "operator": "ends_with",
          "field_type": "default_email",
          "evaluate_on": "requester"
        },
        {
          "name": "vip_user",
          "operator": "selected",
          "field_type": "custom_checkbox",
          "evaluate_on": "requested_for"
        }
      ]
    },
    "action_data": {
      "action": [
        {
          "name": [
            "customField.cf_custom_dropdown_field_with_choices"
          ],
          "values": [
            "3f30c1f7-e86f-4a72-a112-c9bae31eacdd",
            "c5005e35-1e9a-462e-8067-2826d8392efe"
          ],
          "property": "remove"
        }
      ]
    },
    "is_reversible": false,
    "is_validation": false
  },
  {
    "id": 27000007891,
    "created_at": "2023-01-11T09:21:06+03:00",
    "updated_at": "2023-01-12T13:33:25+03:00",
    "name": "BR Rule 5 - Any condition || mandate multiple fields || auto reverse false",
    "module_type": "service_request",
    "item_id": 500,
    "user_type": "agent",
    "form_type": "new_form",
    "state": "active",
    "rule_type": "client_side",
    "description": "",
    "condition_data": {
      "any": [
        {
          "name": "quantity",
          "value": "100",
          "operator": "greater_than",
          "field_type": "quantity",
          "evaluate_on": "service_request"
        },
        {
          "name": "cost",
          "value": "1000",
          "operator": "greater_than_or_eql",
          "field_type": "cost",
          "evaluate_on": "service_request"
        }
      ]
    },
    "action_data": {
      "action": [
        {
          "name": [
            "customField.cf_custom_text_field",
            "customField.cf_custom_paragraph_field",
            "customField.cf_custom_checkbox_field",
            "customField.cf_custom_number_field",
            "customField.cf_custom_dropdown_field_with_choices",
            "customField.cf_custom_dropdown_field_with_locations_lookup",
            "customField.custom_multi_dropdown_field_with_choices",
            "customField.cf_custom_date_amp_time_field",
            "customField.cf_custom_decimal_field",
            "customField.cf_custom_url_field",
            "attachment_ids",
            "customField.cf_country",
            "customField.cf_dynamic_section_checkbox_field_1",
            "customField.cf_dynamic_section_paragraph_field_1"
          ],
          "property": "mandate"
        }
      ]
    },
    "is_reversible": false,
    "is_validation": false
  },
  {
    "id": 27000007893,
    "created_at": "2023-01-11T09:29:00+03:00",
    "updated_at": "2023-03-21T09:07:32+03:00",
    "name": "BR Rule 6 - checkbox is selected || Unmandate default mandatory fields || set options for dyn sec parent || auto reverse false",
    "module_type": "service_request",
    "item_id": 500,
    "user_type": "agent",
    "form_type": "new_form",
    "state": "active",
    "rule_type": "client_side",
    "description": "",
    "condition_data": {
      "all": [
        {
          "name": "customField.cf_custom_checkbox_field",
          "operator": "selected",
          "field_type": "custom_checkbox",
          "evaluate_on": "service_request"
        }
      ]
    },
    "action_data": {
      "action": [
        {
          "name": [
            "customField.cf_custom_mandatory_text_field",
            "customField.cf_custom_mandatory_date_time_field"
          ],
          "property": "unmandate"
        },
        {
          "name": [
            "customField.cf_custom_dropdown_field_with_choices"
          ],
          "values": [
            "acecf90f-90c9-496a-9c84-56544668e47f"
          ],
          "property": "populate"
        }
      ]
    },
    "is_reversible": false,
    "is_validation": false
  },
  {
    "id": 27000007895,
    "created_at": "2023-01-11T09:43:28+03:00",
    "updated_at": "2023-03-21T11:06:01+03:00",
    "name": "BR Rule 7 - dynamic section field condition || set options for nested field",
    "module_type": "service_request",
    "item_id": 500,
    "user_type": "agent",
    "form_type": "new_form",
    "state": "active",
    "rule_type": "client_side",
    "description": "",
    "condition_data": {
      "all": [
        {
          "name": "customField.cf_dynamic_section_checkbox_field_1",
          "operator": "selected",
          "field_type": "custom_checkbox",
          "evaluate_on": "service_request"
        },
        {
          "name": "customField.cf_dynamic_section_date_only_field_1",
          "value": "1 Feb, 2023",
          "operator": "is_not",
          "field_type": "custom_date",
          "evaluate_on": "service_request"
        },
        {
          "name": "customField.cf_dynamic_section_date_amp_time_field_1",
          "value": "customField.cf_custom_date_amp_time_field",
          "operator": "greater_than",
          "field_type": "custom_date",
          "evaluate_on": "service_request",
          "placeholder": "true"
        }
      ]
    },
    "action_data": {
      "action": [
        {
          "name": [
            "customField.cf_country"
          ],
          "values": [
            {
              "display_id": "India_0",
              "nested_options": [
                {
                  "display_id": "Tamil Nadu_1",
                  "nested_options": [
                    {
                      "display_id": "Chennai_2",
                      "nested_options": null
                    }
                  ]
                }
              ]
            }
          ],
          "property": "populate",
          "nested_levels": [
            "customField.cd_04_state",
            "customField.cd_03_city"
          ]
        },
        {
          "name": [
            "customField.cf_transport_ways"
          ],
          "values": [
            {
              "display_id": "Waterways_0",
              "nested_options": [
                {
                  "display_id": "Ship_1",
                  "nested_options": null
                },
                {
                  "display_id": "Submarine_2",
                  "nested_options": null
                },
                {
                  "display_id": "Boat_3",
                  "nested_options": null
                }
              ]
            },
            {
              "display_id": "Airways_4",
              "nested_options": null
            }
          ],
          "property": "populate",
          "nested_levels": [
            "customField.cd_08_sub_category_ways"
          ]
        }
      ]
    },
    "is_reversible": true,
    "is_validation": false
  },
  {
    "id": 27000007895,
    "created_at": "2023-01-11T09:43:28+03:00",
    "updated_at": "2023-03-21T11:06:01+03:00",
    "name": "BR Rule 7 - dynamic section field condition || set options for nested field",
    "module_type": "service_request",
    "item_id": 500,
    "user_type": "agent",
    "form_type": "new_form",
    "state": "active",
    "rule_type": "client_side",
    "description": "",
    "condition_data": {
      "all": [
        {
          "name": "customField.cf_dynamic_section_checkbox_field_1",
          "operator": "selected",
          "field_type": "custom_checkbox",
          "evaluate_on": "service_request"
        },
        {
          "name": "customField.cf_dynamic_section_date_only_field_1",
          "value": "1 Feb, 2023",
          "operator": "is_not",
          "field_type": "custom_date",
          "evaluate_on": "service_request"
        },
        {
          "name": "customField.cf_dynamic_section_date_amp_time_field_1",
          "value": "customField.cf_custom_date_amp_time_field",
          "operator": "greater_than",
          "field_type": "custom_date",
          "evaluate_on": "service_request",
          "placeholder": "true"
        }
      ]
    },
    "action_data": {
      "action": [
        {
          "name": [
            "customField.cf_country"
          ],
          "values": [
            {
              "display_id": "India_0",
              "nested_options": [
                {
                  "display_id": "Tamil Nadu_1",
                  "nested_options": [
                    {
                      "display_id": "Chennai_2",
                      "nested_options": null
                    }
                  ]
                }
              ]
            }
          ],
          "property": "populate",
          "nested_levels": [
            "customField.cd_04_state",
            "customField.cd_03_city"
          ]
        },
        {
          "name": [
            "customField.cf_transport_ways"
          ],
          "values": [
            {
              "display_id": "Waterways_0",
              "nested_options": [
                {
                  "display_id": "Ship_1",
                  "nested_options": null
                },
                {
                  "display_id": "Submarine_2",
                  "nested_options": null
                },
                {
                  "display_id": "Boat_3",
                  "nested_options": null
                }
              ]
            },
            {
              "display_id": "Airways_4",
              "nested_options": null
            }
          ],
          "property": "populate",
          "nested_levels": [
            "customField.cd_08_sub_category_ways"
          ]
        }
      ]
    },
    "is_reversible": false,
    "is_validation": false
  },
  {
    "id": 27000007894,
    "created_at": "2023-01-11T09:35:29+03:00",
    "updated_at": "2023-03-15T13:44:21+03:00",
    "name": "BR Rule 8 -  3rd level nested field 'is' || enable multiple fields || auto reverse false",
    "module_type": "service_request",
    "item_id": 500,
    "user_type": "agent",
    "form_type": "new_form",
    "state": "active",
    "rule_type": "client_side",
    "description": "",
    "condition_data": {
      "all": [
        {
          "name": "customField.cd_03_city",
          "value": "Chennai",
          "operator": "is",
          "field_type": "custom_dropdown",
          "evaluate_on": "service_request"
        }
      ]
    },
    "action_data": {
      "action": [
        {
          "name": [
            "customField.cf_custom_text_field",
            "customField.cf_custom_paragraph_field",
            "customField.cf_custom_checkbox_field",
            "customField.cf_custom_number_field",
            "customField.cf_custom_dropdown_field_with_choices",
            "customField.cf_custom_dropdown_field_with_locations_lookup",
            "customField.custom_multi_dropdown_field_with_choices",
            "customField.cf_custom_date_amp_time_field",
            "customField.cf_custom_decimal_field",
            "customField.cf_custom_url_field",
            "customField.cf_custom_mandatory_text_field",
            "customField.cf_custom_mandatory_date_time_field",
            "attachment_ids",
            "customField.cf_store",
            "customField.cf_dynamic_section_checkbox_field_1",
            "customField.cf_dynamic_section_paragraph_field_1",
            "customField.cf_dynamic_section_date_only_field_1",
            "customField.cf_dynamic_section_date_amp_time_field_1"
          ],
          "property": "enable"
        }
      ]
    },
    "is_reversible": false,
    "is_validation": false
  },
  {
    "id": 27000007896,
    "created_at": "2023-01-11T09:52:53+03:00",
    "updated_at": "2023-01-12T13:34:48+03:00",
    "name": "BR Rule 9 - Qty is gt than 1000 || showing multiple fields || auto reverse false",
    "module_type": "service_request",
    "item_id": 500,
    "user_type": "agent",
    "form_type": "new_form",
    "state": "active",
    "rule_type": "client_side",
    "description": "",
    "condition_data": {
      "all": [
        {
          "name": "quantity",
          "value": "1000",
          "operator": "greater_than",
          "field_type": "quantity",
          "evaluate_on": "service_request"
        }
      ]
    },
    "action_data": {
      "action": [
        {
          "name": [
            "customField.cf_custom_text_field",
            "customField.cf_custom_paragraph_field",
            "customField.cf_custom_checkbox_field",
            "customField.cf_custom_number_field",
            "customField.cf_custom_dropdown_field_with_choices",
            "customField.cf_custom_dropdown_field_with_locations_lookup",
            "customField.custom_multi_dropdown_field_with_choices",
            "customField.cf_custom_date_amp_time_field",
            "customField.cf_custom_decimal_field",
            "customField.cf_custom_url_field",
            "customField.cf_custom_content_field",
            "customField.cf_custom_mandatory_text_field",
            "customField.cf_custom_mandatory_date_time_field",
            "customField.cf_dynamic_section_checkbox_field_1",
            "customField.cf_dynamic_section_paragraph_field_1",
            "attachment_ids",
            "customField.cf_country"
          ],
          "property": "show"
        }
      ]
    },
    "is_reversible": false,
    "is_validation": false
  },
  {
    "id": 27000008003,
    "created_at": "2023-01-17T12:43:56+03:00",
    "updated_at": "2023-03-15T12:38:07+03:00",
    "name": "BR Rule 10 -  3rd level nested field 'is' || disable multiple fields || auto reverse false",
    "module_type": "service_request",
    "item_id": 500,
    "user_type": "agent",
    "form_type": "new_form",
    "state": "active",
    "rule_type": "client_side",
    "description": "",
    "condition_data": {
      "all": [
        {
          "name": "customField.cd_03_city",
          "value": "Coimbatore",
          "operator": "is",
          "field_type": "custom_dropdown",
          "evaluate_on": "service_request"
        }
      ]
    },
    "action_data": {
      "action": [
        {
          "name": [
            "customField.cf_custom_text_field",
            "customField.cf_custom_paragraph_field",
            "customField.cf_custom_checkbox_field",
            "customField.cf_custom_number_field",
            "customField.cf_custom_dropdown_field_with_choices",
            "customField.cf_custom_dropdown_field_with_locations_lookup",
            "customField.custom_multi_dropdown_field_with_choices",
            "customField.cf_custom_date_amp_time_field",
            "customField.cf_custom_decimal_field",
            "customField.cf_custom_url_field",
            "customField.cf_custom_mandatory_text_field",
            "customField.cf_custom_mandatory_date_time_field",
            "customField.cf_dynamic_section_checkbox_field_1",
            "customField.cf_dynamic_section_paragraph_field_1",
            "attachment_ids",
            "customField.cf_store",
            "customField.cf_dynamic_section_date_only_field_1",
            "customField.cf_dynamic_section_date_amp_time_field_1"
          ],
          "property": "disable"
        }
      ]
    },
    "is_reversible": false,
    "is_validation": false
  },
  {
    "id": 27000008020,
    "created_at": "2023-01-18T09:40:56+03:00",
    "updated_at": "2023-01-18T09:43:17+03:00",
    "name": "BR Rule - to disable/hide/mandate child item",
    "module_type": "service_request",
    "item_id": 73,
    "user_type": "agent",
    "form_type": "new_form",
    "state": "active",
    "rule_type": "client_side",
    "description": "",
    "condition_data": {
      "all": [
        {
          "name": "quantity",
          "value": "2",
          "operator": "greater_than",
          "field_type": "quantity",
          "evaluate_on": "service_request"
        }
      ]
    },
    "action_data": {
      "action": [
        {
          "name": [
            "bundleitem_30",
            "bundleitem_74"
          ],
          "property": "mandate"
        },
        {
          "name": [
            "bundleitem_4"
          ],
          "property": "hide"
        },
        {
          "name": [
            "bundleitem_32"
          ],
          "property": "disable"
        }
      ]
    },
    "is_reversible": false,
    "is_validation": false
  },
  {
    "id": 27000008386,
    "created_at": "2023-02-06T07:27:32+03:00",
    "updated_at": "2023-02-06T07:39:21+03:00",
    "name": "BR child rule : If custom checkbox is checked, hide custom text field, populate/remove options from lookup fields",
    "module_type": "service_request",
    "item_id": 74,
    "user_type": "agent",
    "form_type": "both",
    "state": "active",
    "rule_type": "client_side",
    "description": "",
    "condition_data": {
      "any": [
        {
          "name": "customField.cf_custom_checkbox",
          "operator": "selected",
          "field_type": "custom_checkbox",
          "evaluate_on": "service_request"
        },
        {
          "name": "customField.adobe_multi_dd",
          "value": [
            "Two"
          ],
          "getter": "multi_select_field",
          "operator": "includes",
          "field_type": "custom_multi_select_dropdown",
          "column_name": "msf_ri_02",
          "evaluate_on": "service_request"
        }
      ]
    },
    "action_data": {
      "action": [
        {
          "name": [
            "customField.cf_adobe_indesign_custom_text"
          ],
          "property": "hide"
        },
        {
          "name": [
            "customField.cf_department_lookup_dd"
          ],
          "values": [
            9087,
            9089
          ],
          "property": "populate",
          "data_source": "departments"
        },
        {
          "name": [
            "customField.location_lookup_multi_dropdown"
          ],
          "values": [
            12,
            11
          ],
          "property": "populate",
          "data_source": "locations"
        },
        {
          "name": [
            "customField.location_lookup_multi_dropdown"
          ],
          "values": [
            12
          ],
          "property": "remove",
          "data_source": "locations"
        }
      ]
    },
    "is_reversible": true,
    "is_validation": false
  },
  {
    "id": 27000005442,
    "created_at": "2022-08-16T07:26:18+03:00",
    "updated_at": "2023-02-08T13:20:48+03:00",
    "name": "If ordering more than 1 mac book, ask for attachment",
    "module_type": "service_request",
    "item_id": 1,
    "user_type": "both",
    "form_type": "both",
    "state": "active",
    "rule_type": "both",
    "description": "",
    "condition_data": {
      "all": [
        {
          "name": "quantity",
          "value": "1",
          "operator": "greater_than",
          "field_type": "quantity",
          "evaluate_on": "service_request"
        }
      ]
    },
    "action_data": {
      "action": [
        {
          "name": [
            "attachment_ids"
          ],
          "property": "mandate"
        }
      ]
    },
    "is_reversible": true,
    "is_validation": false
  },
  {
    "id": 27000009566,
    "created_at": "2023-03-16T08:58:23+03:00",
    "updated_at": "2023-03-16T08:58:23+03:00",
    "name": "Fill dropdown values in the AI dropdown",
    "module_type": "service_request",
    "item_id": 74,
    "user_type": "agent",
    "form_type": "new_form",
    "state": "active",
    "rule_type": "client_side",
    "description": "",
    "condition_data": {
      "all": null
    },
    "action_data": {
      "action": [
        {
          "name": [
            "customField.cf_adobe_custom_dropdown"
          ],
          "property": "mandate"
        }
      ]
    },
    "is_reversible": false,
    "is_validation": false
  },
  {
    "id": 27000009644,
    "created_at": "2023-03-21T10:05:58+03:00",
    "updated_at": "2023-03-21T10:05:58+03:00",
    "name": "Loaner Item BR - Validate on Form Submission",
    "module_type": "service_request",
    "item_id": 87,
    "user_type": "agent",
    "form_type": "new_form",
    "state": "active",
    "rule_type": "client_side",
    "description": "",
    "condition_data": {
      "all": [
        {
          "name": "location_id",
          "value": "5",
          "operator": "is",
          "field_type": "custom_dropdown",
          "evaluate_on": "service_request"
        },
        {
          "name": "from_date",
          "operator": "is_not_empty",
          "field_type": "custom_date",
          "evaluate_on": "service_request"
        },
        {
          "name": "to_date",
          "value": "2",
          "operator": "atleast_away",
          "field_type": "custom_date",
          "evaluate_on": "service_request"
        }
      ]
    },
    "action_data": {
      "action": [
        {
          "name": [
            "Please select some other date. BR Validation on Form submission"
          ],
          "property": "message"
        }
      ]
    },
    "is_reversible": true,
    "is_validation": true
  }
]