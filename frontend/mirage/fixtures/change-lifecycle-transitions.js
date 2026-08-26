// key: stateFlowId, value: transition data for state flow id
export default {
    1: {
        "1": [
            {
                "id": 129,
                "to_state": 2,
                "entry_criteria": [
                    {
                        "name": "itil_tasks::status",
                        "value": 3,
                        "operator": "is"
                    },
                    {
                        "name": "approval_status",
                        "value": 1,
                        "operator": "is"
                    },
                    {
                        "name": "change_plan",
                        "value": "",
                        "operator": "is_not"
                    },
                    {
                        "name": "cfp_custom_planning_field_1",
                        "value": "",
                        "operator": "is_not"
                    },
                    {
                        "fields": {
                            "124": {
                                "name": "requester_id",
                                "value": "",
                                "operator": "is_not"
                            },
                            "125": {
                                "name": "subject",
                                "value": "",
                                "operator": "is_not"
                            },
                            "126": {
                                "name": "change_type",
                                "value": "",
                                "operator": "is_not"
                            },
                            "127": {
                                "name": "status",
                                "value": "",
                                "operator": "is_not"
                            },
                            "128": {
                                "name": "priority",
                                "value": "",
                                "operator": "is_not"
                            },
                            "129": {
                                "name": "impact",
                                "value": "",
                                "operator": "is_not"
                            },
                            "130": {
                                "name": "risk",
                                "value": "",
                                "operator": "is_not"
                                },
                            "131": {
                                "name": "group",
                                "value": "",
                                "operator": "is_not"
                            },
                            "133": {
                                "name": "description",
                                "value": "",
                                "operator": "is_not"
                            },
                            "134": {
                                "name": "planned_start_date",
                                "value": "",
                                "operator": "is_not"
                            },
                            "135": {
                                "name": "planned_end_date",
                                "value": "",
                                "operator": "is_not"
                            },
                            "137": {
                                "name": "category",
                                "value": "",
                                "operator": "is_not"
                            },
                            "180": {
                                "name": "customFields.custom_paragraph",
                                "value": "",
                                "operator": "is_not",
                                "custom_field": true
                            },
                            "182": {
                                "name": "customFields.custom_text",
                                "value": "",
                                "operator": "is_not",
                                "custom_field": true
                            },
                            "183": {
                                "name": "customFields.custom_checkbox",
                                "type": "boolean",
                                "value": "",
                                "operator": "selected",
                                "custom_field": true
                            },
                            "164": {
                                "name": "customFields.custom_number",
                                "value": "",
                                "operator": "is_not",
                                "custom_field": true
                            },
                        }
                    }
                ]
            },
            {
                "id": 130,
                "to_state": 3,
                "entry_criteria": [
                    {
                        "name": "change_reason",
                        "value": "",
                        "operator": "is_not"
                    },
                    {
                        "fields": {
                            "124": {
                                "name": "requester_id",
                                "value": "",
                                "operator": "is_not"
                            },
                            "125": {
                                "name": "subject",
                                "value": "",
                                "operator": "is_not"
                            },
                            "126": {
                                "name": "change_type",
                                "value": "",
                                "operator": "is_not"
                            },
                            "127": {
                                "name": "status",
                                "value": "",
                                "operator": "is_not"
                            },
                            "128": {
                                "name": "priority",
                                "value": "",
                                "operator": "is_not"
                            },
                            "129": {
                                "name": "impact",
                                "value": "",
                                "operator": "is_not"
                            },
                            "130": {
                                "name": "risk",
                                "value": "",
                                "operator": "is_not"
                            },
                            "133": {
                                "name": "description",
                                "value": "",
                                "operator": "is_not"
                            },
                            "136": {
                                "name": "department_id",
                                "value": "",
                                "operator": "is_not"
                            },
                            "134": {
                                "name": "planned_start_date",
                                "value": "",
                                "operator": "is_not"
                            },
                            "135": {
                                "name": "planned_end_date",
                                "value": "",
                                "operator": "is_not"
                            },
                            "180": {
                                "name": "customFields.custom_paragraph",
                                "value": "",
                                "operator": "is_not",
                                "custom_field": true
                            },
                            "182": {
                                "name": "customFields.custom_text",
                                "value": "",
                                "operator": "is_not",
                                "custom_field": true
                            },
                            "183": {
                                "name": "customFields.custom_checkbox",
                                "type": "boolean",
                                "value": "",
                                "operator": "selected",
                                "custom_field": true
                            },
                            "161": {
                                // invalid field name
                                "name": "customFields.custom_para",
                                "value": "",
                                "operator": "is_not",
                                "custom_field": true
                            }
                        }
                    }
                ]
            }
        ],
        "2": [
            {
                "id": 132,
                "to_state": 4,
                "entry_criteria": [
                    {
                    "name": "backout_plan",
                    "value": "",
                    "operator": "is_not"
                    },
                    {
                    "fields": {
                        "124": {
                            "name": "requester_id",
                            "value": "",
                            "operator": "is_not"
                        },
                        "125": {
                            "name": "subject",
                            "value": "",
                            "operator": "is_not"
                        },
                        "126": {
                            "name": "change_type",
                            "value": "",
                            "operator": "is_not"
                        },
                        "127": {
                            "name": "status",
                            "value": "",
                            "operator": "is_not"
                        },
                        "128": {
                            "name": "priority",
                            "value": "",
                            "operator": "is_not"
                        },
                        "129": {
                            "name": "impact",
                            "value": "",
                            "operator": "is_not"
                        },
                        "130": {
                            "name": "risk",
                            "value": "",
                            "operator": "is_not"
                        },
                        "133": {
                            "name": "description",
                            "value": "",
                            "operator": "is_not"
                        },
                        "134": {
                            "name": "planned_start_date",
                            "value": "",
                            "operator": "is_not"
                        },
                        "135": {
                            "name": "planned_end_date",
                            "value": "",
                            "operator": "is_not"
                        },
                        "180": {
                            "name": "customFields.custom_paragraph",
                            "value": "",
                            "operator": "is_not",
                            "custom_field": true
                        },
                        "182": {
                            "name": "customFields.custom_text",
                            "value": "",
                            "operator": "is_not",
                            "custom_field": true
                        },
                        "183": {
                            "name": "customFields.custom_checkbox",
                            "type": "boolean",
                            "value": "",
                            "operator": "selected",
                            "custom_field": true
                        },
                        "173": {
                            "name": "customFields.custom_dropdown",
                            "value": "",
                            "operator": "is_not",
                            "custom_field": true
                        }
                    }
                }
            ]}
        ],
        "3": [{
                "id": 133,
                "to_state": 4,
                "entry_criteria": [
                    {
                        "name": "backout_plan",
                        "value": "",
                        "operator": "is_not"
                    },
                    {
                        "name": "cfp_custom_planning_field_2",
                        "value": "",
                        "operator": "is_not"
                    },
                    {
                    "fields": {
                        "124": {
                            "name": "requester_id",
                            "value": "",
                            "operator": "is_not"
                        },
                        "125": {
                            "name": "subject",
                            "value": "",
                            "operator": "is_not"
                        },
                        "126": {
                            "name": "change_type",
                            "value": "",
                            "operator": "is_not"
                        },
                        "127": {
                            "name": "status",
                            "value": "",
                            "operator": "is_not"
                        },
                        "128": {
                            "name": "priority",
                            "value": "",
                            "operator": "is_not"
                        },
                        "129": {
                            "name": "impact",
                            "value": "",
                            "operator": "is_not"
                        },
                        "130": {
                            "name": "risk",
                            "value": "",
                            "operator": "is_not"
                        },
                        "133": {
                            "name": "description",
                            "value": "",
                            "operator": "is_not"
                        },
                        "134": {
                            "name": "planned_start_date",
                            "value": "",
                            "operator": "is_not"
                        },
                        "135": {
                            "name": "planned_end_date",
                            "value": "",
                            "operator": "is_not"
                        },
                        "180": {
                            "name": "customFields.custom_paragraph",
                            "value": "",
                            "operator": "is_not",
                            "custom_field": true
                        },
                        "182": {
                            "name": "customFields.custom_text",
                            "value": "",
                            "operator": "is_not",
                            "custom_field": true
                        },
                        "183": {
                            "name": "customFields.custom_checkbox",
                            "type": "boolean",
                            "value": "",
                            "operator": "selected",
                            "custom_field": true
                        },
                        "162": {
                            "name": "customFields.custom_text",
                            "value": "",
                            "operator": "is_not",
                            "custom_field": true
                        }
                    }
                }
            ]}
        ],
        "5": [{
                "id": 135,
                "to_state": 6,
                "entry_criteria": [
                    {
                        "name": "backout_plan",
                        "value": "",
                        "operator": "is_not"
                    },
                    {
                    "fields": {
                        "124": {
                            "name": "requester_id",
                            "value": "",
                            "operator": "is_not"
                        },
                        "125": {
                            "name": "subject",
                            "value": "",
                            "operator": "is_not"
                        },
                        "126": {
                            "name": "change_type",
                            "value": "",
                            "operator": "is_not"
                        },
                        "127": {
                            "name": "status",
                            "value": "",
                            "operator": "is_not"
                        },
                        "128": {
                            "name": "priority",
                            "value": "",
                            "operator": "is_not"
                        },
                        "129": {
                            "name": "impact",
                            "value": "",
                            "operator": "is_not"
                        },
                        "130": {
                            "name": "risk",
                            "value": "",
                            "operator": "is_not"
                        },
                        "133": {
                            "name": "description",
                            "value": "",
                            "operator": "is_not"
                        },
                        "134": {
                            "name": "planned_start_date",
                            "value": "",
                            "operator": "is_not"
                        },
                        "135": {
                            "name": "planned_end_date",
                            "value": "",
                            "operator": "is_not"
                        },
                        "180": {
                            "name": "customFields.custom_paragraph",
                            "value": "",
                            "operator": "is_not",
                            "custom_field": true
                        },
                        "182": {
                            "name": "customFields.custom_text",
                            "value": "",
                            "operator": "is_not",
                            "custom_field": true
                        },
                        "183": {
                            "name": "customFields.custom_checkbox",
                            "type": "boolean",
                            "value": "",
                            "operator": "selected",
                            "custom_field": true
                        },
                        "174": {
                            "name": "customFields.custom_date",
                            "value": "",
                            "operator": "is_not",
                            "custom_field": true
                        }
                    }
                }
            ]}
        ],
        "6": []
    },
    2: {
        "1": [
            {
                "id": 129,
                "to_state": 2,
                "entry_criteria": [
                    {
                        "fields": {
                            "124": {
                                "name": "requester_id",
                                "value": "",
                                "operator": "is_not"
                            },
                            "125": {
                                "name": "subject",
                                "value": "",
                                "operator": "is_not"
                            },
                            "126": {
                                "name": "change_type",
                                "value": "",
                                "operator": "is_not"
                            },
                            "127": {
                                "name": "status",
                                "value": "",
                                "operator": "is_not"
                            },
                            "128": {
                                "name": "priority",
                                "value": "",
                                "operator": "is_not"
                            },
                            "129": {
                                "name": "impact",
                                "value": "",
                                "operator": "is_not"
                            },
                            "130": {
                                "name": "risk",
                                "value": "",
                                "operator": "is_not"
                            },
                            "133": {
                                "name": "description",
                                "value": "",
                                "operator": "is_not"
                            },
                            "134": {
                                "name": "planned_start_date",
                                "value": "",
                                "operator": "is_not"
                            },
                            "135": {
                                "name": "planned_end_date",
                                "value": "",
                                "operator": "is_not"
                            },
                            "137": {
                                "name": "category",
                                "value": "",
                                "operator": "is_not"
                            },
                            "180": {
                                "name": "customFields.custom_paragraph",
                                "value": "",
                                "operator": "is_not",
                                "custom_field": true
                            },
                            "182": {
                                "name": "customFields.custom_text",
                                "value": "",
                                "operator": "is_not",
                                "custom_field": true
                            },
                            "183": {
                                "name": "customFields.custom_checkbox",
                                "type": "boolean",
                                "value": "",
                                "operator": "selected",
                                "custom_field": true
                            },
                            "164": {
                                // invalid field name
                                "name": "customFields.custom_number_1",
                                "value": "",
                                "operator": "is_not",
                                "custom_field": true
                            },
                        }
                    }
                ]
            },
            {
                "id": 135,
                "to_state": 6,
                "entry_criteria": [
                    {
                        "name": "backout_plan",
                        "value": "",
                        "operator": "is_not"
                    },
                    {
                    "fields": {
                        "124": {
                            "name": "requester_id",
                            "value": "",
                            "operator": "is_not"
                        },
                        "125": {
                            "name": "subject",
                            "value": "",
                            "operator": "is_not"
                        },
                        "126": {
                            "name": "change_type",
                            "value": "",
                            "operator": "is_not"
                        },
                        "127": {
                            "name": "status",
                            "value": "",
                            "operator": "is_not"
                        },
                        "128": {
                            "name": "priority",
                            "value": "",
                            "operator": "is_not"
                        },
                        "129": {
                            "name": "impact",
                            "value": "",
                            "operator": "is_not"
                        },
                        "130": {
                            "name": "risk",
                            "value": "",
                            "operator": "is_not"
                        },
                        "133": {
                            "name": "description",
                            "value": "",
                            "operator": "is_not"
                        },
                        "134": {
                            "name": "planned_start_date",
                            "value": "",
                            "operator": "is_not"
                        },
                        "135": {
                            "name": "planned_end_date",
                            "value": "",
                            "operator": "is_not"
                        },
                        "180": {
                            "name": "customFields.custom_paragraph",
                            "value": "",
                            "operator": "is_not",
                            "custom_field": true
                        },
                        "182": {
                            "name": "customFields.custom_text",
                            "value": "",
                            "operator": "is_not",
                            "custom_field": true
                        },
                        "183": {
                            "name": "customFields.custom_checkbox",
                            "type": "boolean",
                            "value": "",
                            "operator": "selected",
                            "custom_field": true
                        },
                        "174": {
                            "name": "customFields.custom_date",
                            "value": "",
                            "operator": "is_not",
                            "custom_field": true
                        }
                    }
                }]
            }
        ],
        "2": [{
            "id": 136,
            "to_state": 6,
            "entry_criteria": [
                {
                    "name": "backout_plan",
                    "value": "",
                    "operator": "is_not"
                },
                {
                "fields": {
                    "124": {
                        "name": "requester_id",
                        "value": "",
                        "operator": "is_not"
                    },
                    "125": {
                        "name": "subject",
                        "value": "",
                        "operator": "is_not"
                    },
                    "126": {
                        "name": "change_type",
                        "value": "",
                        "operator": "is_not"
                    },
                    "127": {
                        "name": "status",
                        "value": "",
                        "operator": "is_not"
                    },
                    "128": {
                        "name": "priority",
                        "value": "",
                        "operator": "is_not"
                    },
                    "129": {
                        "name": "impact",
                        "value": "",
                        "operator": "is_not"
                    },
                    "130": {
                        "name": "risk",
                        "value": "",
                        "operator": "is_not"
                    },
                    "133": {
                        "name": "description",
                        "value": "",
                        "operator": "is_not"
                    },
                    "134": {
                        "name": "planned_start_date",
                        "value": "",
                        "operator": "is_not"
                    },
                    "135": {
                        "name": "planned_end_date",
                        "value": "",
                        "operator": "is_not"
                    },
                    "180": {
                        "name": "customFields.custom_paragraph",
                        "value": "",
                        "operator": "is_not",
                        "custom_field": true
                    },
                    "182": {
                        "name": "customFields.custom_text",
                        "value": "",
                        "operator": "is_not",
                        "custom_field": true
                    },
                    "183": {
                        "name": "customFields.custom_checkbox",
                        "type": "boolean",
                        "value": "",
                        "operator": "selected",
                        "custom_field": true
                    },
                    "174": {
                        "name": "customFields.custom_date",
                        "value": "",
                        "operator": "is_not",
                        "custom_field": true
                    }
                }
            }]
        }],
        "6": []
    }
}
