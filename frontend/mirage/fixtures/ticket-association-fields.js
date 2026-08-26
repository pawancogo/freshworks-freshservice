export default [
  {
    "service_item": [
      {
        "name": "catalog_item_ids",
        "field_type": "default_catalog_item_ids",
        "label": "Service item",
        "default_field": true,
        "choices": []
      },
      {
        "name": "catalog_category_ids",
        "field_type": "default_catalog_category_ids",
        "label": "Service category",
        "default_field": true,
        "choices": [
            {
                "id": 27000064704,
                "value": "Hardware Provisioning"
            },
            {
                "id": 27000064705,
                "value": "Software Installation"
            },
            {
                "id": 27000064706,
                "value": "HR Management"
            },
            {
                "id": 27000064707,
                "value": "Data Services"
            },
            {
                "id": 27000064708,
                "value": "Application Access"
            },
            {
                "id": 27000064709,
                "value": "Facilities Management"
            },
            {
                "id": 27000064710,
                "value": "Marketing"
            },
            {
                "id": 27000064711,
                "value": "Finance"
            },
            {
                "id": 27000064712,
                "value": "Travel Desk"
            },
            {
                "id": 27000253283,
                "value": "Loaner Category"
            },
            {
                "id": 27000305310,
                "value": "Child Items Category"
            }
        ]
      }
    ],
    "requester": [
      {
        "name": "requester_vip",
        "field_type": "default_requester_vip",
        "label": "VIP",
        "default_field": true,
        "choices": []
      },
      {
        "name": "requester_location_id",
        "field_type": "default_requester_location_id",
        "label": "Location",
        "default_field": true,
        "choices": []
      },
      {
        "name": "requester_department_ids",
        "field_type": "default_requester_department_ids",
        "label": "Department",
        "default_field": true,
        "choices": []
      },
      {
        "name": "requester_requester_group_ids",
        "field_type": "default_requester_requester_group_ids",
        "label": "Requester group",
        "default_field": true,
        "choices": []
      }
    ],
    "associated_assets": [
      {
        "name": "associated_assets",
        "field_type": "default_associated_assets",
        "label": "Name",
        "default_field": true,
        "choices": []
      },
        {
          "name": "associated_asset_types",
          "field_type": "default_associated_asset_types",
          "label": "Type",
          "default_field": true,
          "choices": []
        },
        {
          "name": "associated_asset_managed_bys",
          "field_type": "default_associated_asset_managed_bys",
          "label": "Managed by",
          "default_field": true,
          "choices": []
      },
        {
          "name": "associated_asset_managed_by_groups",
          "field_type": "default_associated_asset_managed_by_groups",
          "label": "Managed by group",
          "default_field": true,
          "choices": []
        }
    ],
    "impacted_services": [
      {
        "name": "impacted_services",
        "field_type": "default_impacted_services",
        "label": "Name",
        "default_field": true,
        "choices": []
      },
      {
        "name": "impacted_services_types",
        "field_type": "default_impacted_services_types",
        "label": "Type",
        "default_field": true,
        "choices": []
      },
      {
        "name": "impacted_services_managed_bys",
        "field_type": "default_impacted_services_managed_bys",
        "label": "Managed by",
        "default_field": true,
        "choices": []
      },
      {
        "name": "impacted_services_managed_by_groups",
        "field_type": "default_impacted_services_managed_by_groups",
        "label": "Managed by group",
        "default_field": true,
        "choices": []
      }
    ],
    "associated_inventory": [
        {
            "name": "associated_itam_ci_managed_bys",
            "field_type": "default_associated_itam_ci_managed_bys",
            "label": "Managed by",
            "default_field": true,
            "choices": []
        },
        {
            "name": "associated_itam_ci_managed_by_groups",
            "field_type": "default_associated_itam_ci_managed_by_groups",
            "label": "Managed by group",
            "default_field": true,
            "choices": []
        },
        {
            "name": "associated_itam_category",
            "field_type": "default_associated_itam_category",
            "label": "Inventory Category",
            "default_field": true,
            "choices": [
                {
                    "value": "devices",
                    "label": "Devices",
                    "nested_selection_fields": [
                        {
                            "name": "associated_itam_devices",
                            "field_type": "default_associated_itam_devices",
                            "label": "Device Name",
                            "default_field": true,
                            "choices": []
                        },
                        {
                            "name": "associated_itam_device_types",
                            "field_type": "default_associated_itam_device_types",
                            "label": "Type",
                            "default_field": true,
                            "choices": [
                                {
                                    "id": 1,
                                    "value": "Unknown"
                                },
                                {
                                    "id": 2,
                                    "value": "Physical"
                                },
                                {
                                    "id": 3,
                                    "value": "Virtual"
                                },
                                {
                                    "id": 4,
                                    "value": "Cluster"
                                }
                            ]
                        },
                        {
                            "name": "associated_itam_device_physicalsubtypes",
                            "field_type": "default_associated_itam_device_physicalsubtypes",
                            "label": "Physical Sub-Type",
                            "default_field": true,
                            "choices": []
                        },
                        {
                            "name": "associated_itam_device_virtualsubtypes",
                            "field_type": "default_associated_itam_device_virtualsubtypes",
                            "label": "Virtual Sub-Type",
                            "default_field": true,
                            "choices": [
                                {
                                    "id": 1,
                                    "value": "Internal VM"
                                },
                                {
                                    "id": 2,
                                    "value": "Amazon EC2 Instance"
                                }
                            ]
                        }
                    ]
                },
                {
                    "value": "assets",
                    "label": "Assets",
                    "nested_selection_fields": [
                        {
                            "name": "associated_itam_assets",
                            "field_type": "default_associated_itam_assets",
                            "label": "Asset Name",
                            "default_field": true,
                            "choices": []
                        },
                        {
                            "name": "associated_itam_asset_types",
                            "field_type": "default_associated_itam_asset_types",
                            "label": "Type",
                            "default_field": true,
                            "choices": []
                        }
                    ]
                },
                {
                    "value": "resources",
                    "label": "Resources",
                    "nested_selection_fields": [
                        {
                            "name": "associated_itam_resources",
                            "field_type": "default_associated_itam_resources",
                            "label": "Resource Name",
                            "default_field": true,
                            "choices": []
                        }
                    ]
                }
            ]
        }
    ],
    "impacted_itam_services": [
        {
            "name": "impacted_itam_services_managed_bys",
            "field_type": "default_impacted_itam_services_managed_bys",
            "label": "Managed by",
            "default_field": true,
            "choices": []
        },
        {
            "name": "impacted_itam_services_managed_by_groups",
            "field_type": "default_impacted_itam_services_managed_by_groups",
            "label": "Managed by group",
            "default_field": true,
            "choices": []
        },
        {
            "name": "impacted_itam_business_services",
            "field_type": "default_impacted_itam_business_services",
            "label": "Name",
            "default_field": true,
            "choices": []
        },
        {
            "name": "impacted_itam_business_services_types",
            "field_type": "default_impacted_itam_business_services_types",
            "label": "Type",
            "default_field": true,
            "choices": []
        }
    ],
    "ticket": [
        {
            "name": "status",
            "field_type": "default_status",
            "label": "Status",
            "default_field": true,
            "choices": [
                { "id": 2, "value": "Open" },
                { "id": 3, "value": "Pending" },
                { "id": 4, "value": "Resolved" },
                { "id": 5, "value": "Closed" }
            ]
        },
        {
            "name": "category",
            "field_type": "nested_category",
            "label": "Category",
            "default_field": true,
            "inputType": "power-select-dependent-field",
            "isNestedField": true,
            "nestedFields": [
                { "name": "category", "level": 1, "label": "Category" },
                { "name": "subcategory", "level": 2, "label": "Subcategory" },
                { "name": "item", "level": 3, "label": "Item" }
            ],
            "choices": [
                {
                    "id": 1,
                    "value": "Hardware",
                    "nested_options": [
                        {
                            "id": 2,
                            "value": "Computer",
                            "nested_options": [
                                { "id": 3, "value": "Mac" },
                                { "id": 4, "value": "PC" }
                            ]
                        },
                        {
                            "id": 5,
                            "value": "Printer",
                            "nested_options": [
                                { "id": 6, "value": "Inkjet" },
                                { "id": 7, "value": "Laser" }
                            ]
                        }
                    ]
                },
                {
                    "id": 8,
                    "value": "Software",
                    "nested_options": [
                        {
                            "id": 9,
                            "value": "Operating System",
                            "nested_options": [
                                { "id": 10, "value": "Windows" },
                                { "id": 11, "value": "macOS" }
                            ]
                        }
                    ]
                }
            ],
            "operatorChoices": [
                { "value": "is", "label": "is" }
            ]
        }
    ]
  }
]