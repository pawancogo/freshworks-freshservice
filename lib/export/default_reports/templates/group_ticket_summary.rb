# frozen_string_literal: true
class Export::DefaultReports::Templates::GroupTicketSummary
  class << self
    def payload(user, attribute_helper, _report_type)
      base_payload(user, attribute_helper, 'Compare the performance of groups based on ticket response and resolution')
    end

    private

    def base_payload(user, attribute_helper, description)
      resource_id_tkt = attribute_helper.fetch_resource_id('helpdesk_ticket')
      resource_user_id = attribute_helper.fetch_resource_id('helpdesk_user')
      application_id = Export::CustomReports::Constants::Common::ANALYTIC_APPLICATION_ID
      tenant_id = Account.current.id

      {
        "widgets": [
          {
            "existingId": 1,
            "title": "Group ticket summary",
            "widgetType": "REPORT",
            "type": "CUSTOMIZED",
            "styling": {
              "chart": {
                "colors": [
                  {
                    "type": "DATA_GRID",
                    "color": {
                      "lines": "#dadfe3",
                      "cellBg": "#ffffff",
                      "cellText": "#12344D",
                      "headerBg": "#F5F7F9",
                      "headerText": "#475867"
                    }
                  }
                ]
              }
            },
            "resourceId": resource_id_tkt,
            "chartType": "sheet_table",
            "metrics": [
              {
                "source": {
                  "applicationId": application_id,
                  "tenantId": tenant_id
                },
                "applicationId": application_id,
                "function": "COUNT",
                "reportId": 1,
                "resource": {
                  "id": resource_id_tkt,
                  "applicationId": application_id,
                  "label": "Tickets",
                  "physicalResource": {
                    "id": resource_id_tkt,
                    "name": "helpdesk_ticket"
                  },
                  "custom": false
                },
                "performanceMetric": false,
                "isSelected": false,
                "isDerived": false,
                "isCollapse": false,
                "label": "Tickets Resolved",
                "sortIndex": 1,
                "isHistoricOrTimeSpent": false,
                "nestedFilter": {
                  "filtersMap": {
                    "1": {
                      "attribute": {
                        "id": attribute_helper.fetch_attribute_id('Resolved Date')['attributeId']
                      },
                      "operator": "DATE_RANGE_DIMENSION",
                      "global": false,
                      "restricted": false
                    }
                  },
                  "equation": "(1)",
                  "nestedFilterModule": "METRIC",
                  "updatable": true,
                  "empty": false
                },
                "configs": [
                  {
                    "association": {
                      "1": {
                        "id": attribute_helper.fetch_attribute_id('agent_id')['association_id']
                      }
                    },
                    "attribute": {
                      "id": attribute_helper.fetch_attribute_id('agent_id')['attributeId'],
                      "label": "Name",
                      "dataType": "String",
                      "resource": {
                        "id": resource_user_id,
                        "applicationId": application_id,
                        "label": "Users",
                        "physicalResource": {
                          "id": resource_user_id,
                          "name": "helpdesk_user"
                        },
                        "custom": false
                      },
                      "fetchCustom": false,
                      "type": "DIRECT",
                      "isHistoricOrTimeSpent": false,
                      "isCustom": false,
                      "dynamicFiltersSupported": [
                        "ME"
                      ],
                      "filterMandatory": false,
                      "searchEnabled": true,
                      "dependant": false,
                      "userDefined": false,
                      "enumerated": false,
                      "oneToManyCol": false
                    },
                    "label": "Name",
                    "index": 1,
                    "resourceId": resource_id_tkt,
                    "sortType": "asc",
                    "retain": false,
                    "splitrows": false,
                    "primary": false,
                    "paragraphField": false,
                    "groupByColumn": true,
                    "sortColumn": true,
                    "selected": false,
                    "hyperLink": false,
                    "oneToManyCol": false
                  },
                  {
                    "attribute": {
                      "id": attribute_helper.fetch_attribute_id('Last Updated Date')['attributeId'],
                      "label": "Last Updated Date",
                      "dataType": "Timestamp",
                      "resource": {
                        "id": resource_id_tkt,
                        "applicationId": application_id,
                        "label": "Tickets",
                        "physicalResource": {
                          "id": resource_id_tkt,
                          "name": "helpdesk_ticket"
                        },
                        "custom": false
                      },
                      "fetchCustom": false,
                      "type": "DIRECT",
                      "isHistoricOrTimeSpent": false,
                      "isCustom": false,
                      "filterMandatory": false,
                      "searchEnabled": false,
                      "dependant": false,
                      "userDefined": false,
                      "enumerated": false,
                      "oneToManyCol": false
                    },
                    "label": "Last Updated Date",
                    "index": 2,
                    "resourceId": resource_id_tkt,
                    "retain": false,
                    "splitrows": false,
                    "primary": false,
                    "paragraphField": false,
                    "groupByColumn": false,
                    "sortColumn": true,
                    "selected": false,
                    "hyperLink": false,
                    "oneToManyCol": false
                  },
                  {
                    "attribute": {
                      "id": attribute_helper.fetch_attribute_id('Urgency')['attributeId'],
                      "label": "Urgency",
                      "dataType": "String",
                      "resource": {
                        "id": resource_id_tkt,
                        "applicationId": application_id,
                        "label": "Tickets",
                        "physicalResource": {
                          "id": resource_id_tkt,
                          "name": "helpdesk_ticket"
                        },
                        "custom": false
                      },
                      "fetchCustom": false,
                      "type": "DIRECT",
                      "isHistoricOrTimeSpent": false,
                      "isCustom": false,
                      "filterMandatory": false,
                      "searchEnabled": false,
                      "dependant": false,
                      "userDefined": false,
                      "enumerated": true,
                      "oneToManyCol": false
                    },
                    "label": "Urgency",
                    "index": 3,
                    "resourceId": resource_id_tkt,
                    "retain": false,
                    "splitrows": false,
                    "primary": false,
                    "paragraphField": false,
                    "groupByColumn": false,
                    "sortColumn": false,
                    "selected": false,
                    "hyperLink": false,
                    "oneToManyCol": false
                  },
                  {
                    "attribute": {
                      "id": attribute_helper.fetch_attribute_id('First Response Date')['attributeId'],
                      "label": "First Response Date",
                      "dataType": "Timestamp",
                      "resource": {
                        "id": resource_id_tkt,
                        "applicationId": application_id,
                        "label": "Tickets",
                        "physicalResource": {
                          "id": resource_id_tkt,
                          "name": "helpdesk_ticket"
                        },
                        "custom": false
                      },
                      "fetchCustom": false,
                      "type": "DIRECT",
                      "isHistoricOrTimeSpent": false,
                      "isCustom": false,
                      "filterMandatory": false,
                      "searchEnabled": false,
                      "dependant": false,
                      "userDefined": false,
                      "enumerated": false,
                      "oneToManyCol": false
                    },
                    "label": "First Response Date",
                    "index": 4,
                    "resourceId": resource_id_tkt,
                    "retain": false,
                    "splitrows": false,
                    "primary": false,
                    "paragraphField": false,
                    "groupByColumn": false,
                    "sortColumn": false,
                    "selected": false,
                    "hyperLink": false,
                    "oneToManyCol": false
                  },
                  {
                    "attribute": {
                      "id": attribute_helper.fetch_attribute_id('Item Category')['attributeId'],
                      "label": "Item Category",
                      "dataType": "String",
                      "resource": {
                        "id": resource_id_tkt,
                        "applicationId": application_id,
                        "label": "Tickets",
                        "physicalResource": {
                          "id": resource_id_tkt,
                          "name": "helpdesk_ticket"
                        },
                        "custom": false
                      },
                      "fetchCustom": false,
                      "type": "DIRECT",
                      "isHistoricOrTimeSpent": false,
                      "isCustom": false,
                      "filterMandatory": false,
                      "searchEnabled": false,
                      "dependant": false,
                      "userDefined": false,
                      "enumerated": true,
                      "oneToManyCol": false
                    },
                    "label": "Item Category",
                    "index": 5,
                    "resourceId": resource_id_tkt,
                    "retain": false,
                    "splitrows": false,
                    "primary": false,
                    "paragraphField": false,
                    "groupByColumn": false,
                    "sortColumn": false,
                    "selected": false,
                    "hyperLink": false,
                    "oneToManyCol": false
                  },
                  {
                    "attribute": {
                      "id": attribute_helper.fetch_attribute_id('Child Tickets Count')['attributeId'],
                      "label": "Child Tickets Count",
                      "dataType": "Integer",
                      "resource": {
                        "id": resource_id_tkt,
                        "applicationId": application_id,
                        "label": "Tickets",
                        "physicalResource": {
                          "id": resource_id_tkt,
                          "name": "helpdesk_ticket"
                        },
                        "custom": false
                      },
                      "fetchCustom": false,
                      "type": "DIRECT",
                      "isHistoricOrTimeSpent": false,
                      "isCustom": false,
                      "filterMandatory": false,
                      "searchEnabled": false,
                      "dependant": false,
                      "userDefined": false,
                      "enumerated": false,
                      "oneToManyCol": false
                    },
                    "label": "Child Tickets Count",
                    "index": 6,
                    "resourceId": resource_id_tkt,
                    "retain": false,
                    "splitrows": false,
                    "primary": false,
                    "paragraphField": false,
                    "groupByColumn": false,
                    "sortColumn": false,
                    "selected": false,
                    "hyperLink": false,
                    "oneToManyCol": false
                  },
                  {
                    "attribute": {
                      "id": attribute_helper.fetch_attribute_id('Avg Response Time')['attributeId'],
                      "label": "Avg Response Time",
                      "dataType": "Long",
                      "attributeTypeValue": 15,
                      "measureUnit": "MILLISECONDS",
                      "resource": {
                        "id": resource_id_tkt,
                        "applicationId": application_id,
                        "label": "Tickets",
                        "physicalResource": {
                          "id": resource_id_tkt,
                          "name": "helpdesk_ticket"
                        },
                        "custom": false
                      },
                      "fetchCustom": false,
                      "type": "DIRECT",
                      "isHistoricOrTimeSpent": false,
                      "isCustom": false,
                      "filterMandatory": false,
                      "searchEnabled": false,
                      "dependant": false,
                      "userDefined": false,
                      "enumerated": false,
                      "oneToManyCol": false
                    },
                    "label": "Avg Response Time",
                    "index": 7,
                    "resourceId": resource_id_tkt,
                    "retain": false,
                    "splitrows": false,
                    "primary": false,
                    "paragraphField": false,
                    "groupByColumn": false,
                    "sortColumn": false,
                    "selected": false,
                    "hyperLink": false,
                    "oneToManyCol": false
                  },
                  {
                    "attribute": {
                      "id": attribute_helper.fetch_attribute_id('ID')['attributeId'],
                      "label": "ID",
                      "dataType": "String",
                      "resource": {
                        "id": resource_id_tkt,
                        "applicationId": application_id,
                        "label": "Tickets",
                        "physicalResource": {
                          "id": resource_id_tkt,
                          "name": "helpdesk_ticket"
                        },
                        "custom": false
                      },
                      "fetchCustom": false,
                      "type": "DIRECT",
                      "isHistoricOrTimeSpent": false,
                      "isCustom": false,
                      "filterMandatory": false,
                      "searchEnabled": true,
                      "dependant": false,
                      "userDefined": false,
                      "enumerated": false,
                      "oneToManyCol": false
                    },
                    "label": "ID",
                    "index": 8,
                    "resourceId": resource_id_tkt,
                    "retain": false,
                    "splitrows": false,
                    "primary": false,
                    "paragraphField": false,
                    "groupByColumn": false,
                    "sortColumn": false,
                    "selected": false,
                    "hyperLink": true,
                    "oneToManyCol": false
                  }
                ]
              },
              {
                "source": {
                  "applicationId": application_id,
                  "tenantId": tenant_id
                },
                "applicationId": application_id,
                "function": "COUNT",
                "reportId": 1,
                "resource": {
                  "id": resource_id_tkt,
                  "applicationId": application_id,
                  "label": "Tickets",
                  "physicalResource": {
                    "id": resource_id_tkt,
                    "name": "helpdesk_ticket"
                  },
                  "custom": false
                },
                "performanceMetric": false,
                "isSelected": false,
                "isDerived": false,
                "isCollapse": false,
                "label": "On Time Resolution",
                "sortIndex": 2,
                "isHistoricOrTimeSpent": false,
                "nestedFilter": {
                  "filtersMap": {
                    "1": {
                      "attribute": {
                        "id": attribute_helper.fetch_attribute_id('Resolution Status')['attributeId']
                      },
                      "operator": "IS",
                      "filterValue": {
                        "type": "SINGLE",
                        "value": "Within SLA"
                      },
                      "global": false,
                      "restricted": false
                    },
                    "2": {
                      "attribute": {
                        "id": attribute_helper.fetch_attribute_id('Resolved Date')['attributeId']
                      },
                      "operator": "DATE_RANGE_DIMENSION",
                      "global": false,
                      "restricted": false
                    }
                  },
                  "equation": "(1A2)",
                  "nestedFilterModule": "METRIC",
                  "updatable": true,
                  "empty": false
                },
                "configs": [
                  {
                    "association": {
                      "1": {
                        "id": attribute_helper.fetch_attribute_id('agent_id')['association_id']
                      }
                    },
                    "attribute": {
                      "id": attribute_helper.fetch_attribute_id('agent_id')['attributeId'],
                      "label": "Name",
                      "dataType": "String",
                      "resource": {
                        "id": resource_user_id,
                        "applicationId": application_id,
                        "label": "Users",
                        "physicalResource": {
                          "id": resource_user_id,
                          "name": "helpdesk_user"
                        },
                        "custom": false
                      },
                      "fetchCustom": false,
                      "type": "DIRECT",
                      "isHistoricOrTimeSpent": false,
                      "isCustom": false,
                      "dynamicFiltersSupported": [
                        "ME"
                      ],
                      "filterMandatory": false,
                      "searchEnabled": true,
                      "dependant": false,
                      "userDefined": false,
                      "enumerated": false,
                      "oneToManyCol": false
                    },
                    "label": "Name",
                    "index": 1,
                    "resourceId": resource_id_tkt,
                    "sortType": "asc",
                    "retain": false,
                    "splitrows": false,
                    "primary": false,
                    "paragraphField": false,
                    "groupByColumn": true,
                    "sortColumn": true,
                    "selected": false,
                    "hyperLink": false,
                    "oneToManyCol": false
                  },
                  {
                    "attribute": {
                      "id": attribute_helper.fetch_attribute_id('Last Updated Date')['attributeId'],
                      "label": "Last Updated Date",
                      "dataType": "Timestamp",
                      "resource": {
                        "id": resource_id_tkt,
                        "applicationId": application_id,
                        "label": "Tickets",
                        "physicalResource": {
                          "id": resource_id_tkt,
                          "name": "helpdesk_ticket"
                        },
                        "custom": false
                      },
                      "fetchCustom": false,
                      "type": "DIRECT",
                      "isHistoricOrTimeSpent": false,
                      "isCustom": false,
                      "filterMandatory": false,
                      "searchEnabled": false,
                      "dependant": false,
                      "userDefined": false,
                      "enumerated": false,
                      "oneToManyCol": false
                    },
                    "label": "Last Updated Date",
                    "index": 2,
                    "resourceId": resource_id_tkt,
                    "retain": false,
                    "splitrows": false,
                    "primary": false,
                    "paragraphField": false,
                    "groupByColumn": false,
                    "sortColumn": true,
                    "selected": false,
                    "hyperLink": false,
                    "oneToManyCol": false
                  },
                  {
                    "attribute": {
                      "id": attribute_helper.fetch_attribute_id('Urgency')['attributeId'],
                      "label": "Urgency",
                      "dataType": "String",
                      "resource": {
                        "id": resource_id_tkt,
                        "applicationId": application_id,
                        "label": "Tickets",
                        "physicalResource": {
                          "id": resource_id_tkt,
                          "name": "helpdesk_ticket"
                        },
                        "custom": false
                      },
                      "fetchCustom": false,
                      "type": "DIRECT",
                      "isHistoricOrTimeSpent": false,
                      "isCustom": false,
                      "filterMandatory": false,
                      "searchEnabled": false,
                      "dependant": false,
                      "userDefined": false,
                      "enumerated": true,
                      "oneToManyCol": false
                    },
                    "label": "Urgency",
                    "index": 3,
                    "resourceId": resource_id_tkt,
                    "retain": false,
                    "splitrows": false,
                    "primary": false,
                    "paragraphField": false,
                    "groupByColumn": false,
                    "sortColumn": false,
                    "selected": false,
                    "hyperLink": false,
                    "oneToManyCol": false
                  },
                  {
                    "attribute": {
                      "id": attribute_helper.fetch_attribute_id('First Response Date')['attributeId'],
                      "label": "First Response Date",
                      "dataType": "Timestamp",
                      "resource": {
                        "id": resource_id_tkt,
                        "applicationId": application_id,
                        "label": "Tickets",
                        "physicalResource": {
                          "id": resource_id_tkt,
                          "name": "helpdesk_ticket"
                        },
                        "custom": false
                      },
                      "fetchCustom": false,
                      "type": "DIRECT",
                      "isHistoricOrTimeSpent": false,
                      "isCustom": false,
                      "filterMandatory": false,
                      "searchEnabled": false,
                      "dependant": false,
                      "userDefined": false,
                      "enumerated": false,
                      "oneToManyCol": false
                    },
                    "label": "First Response Date",
                    "index": 4,
                    "resourceId": resource_id_tkt,
                    "retain": false,
                    "splitrows": false,
                    "primary": false,
                    "paragraphField": false,
                    "groupByColumn": false,
                    "sortColumn": false,
                    "selected": false,
                    "hyperLink": false,
                    "oneToManyCol": false
                  },
                  {
                    "attribute": {
                      "id": attribute_helper.fetch_attribute_id('Item Category')['attributeId'],
                      "label": "Item Category",
                      "dataType": "String",
                      "resource": {
                        "id": resource_id_tkt,
                        "applicationId": application_id,
                        "label": "Tickets",
                        "physicalResource": {
                          "id": resource_id_tkt,
                          "name": "helpdesk_ticket"
                        },
                        "custom": false
                      },
                      "fetchCustom": false,
                      "type": "DIRECT",
                      "isHistoricOrTimeSpent": false,
                      "isCustom": false,
                      "filterMandatory": false,
                      "searchEnabled": false,
                      "dependant": false,
                      "userDefined": false,
                      "enumerated": true,
                      "oneToManyCol": false
                    },
                    "label": "Item Category",
                    "index": 5,
                    "resourceId": resource_id_tkt,
                    "retain": false,
                    "splitrows": false,
                    "primary": false,
                    "paragraphField": false,
                    "groupByColumn": false,
                    "sortColumn": false,
                    "selected": false,
                    "hyperLink": false,
                    "oneToManyCol": false
                  },
                  {
                    "attribute": {
                      "id": attribute_helper.fetch_attribute_id('Child Tickets Count')['attributeId'],
                      "label": "Child Tickets Count",
                      "dataType": "Integer",
                      "resource": {
                        "id": resource_id_tkt,
                        "applicationId": application_id,
                        "label": "Tickets",
                        "physicalResource": {
                          "id": resource_id_tkt,
                          "name": "helpdesk_ticket"
                        },
                        "custom": false
                      },
                      "fetchCustom": false,
                      "type": "DIRECT",
                      "isHistoricOrTimeSpent": false,
                      "isCustom": false,
                      "filterMandatory": false,
                      "searchEnabled": false,
                      "dependant": false,
                      "userDefined": false,
                      "enumerated": false,
                      "oneToManyCol": false
                    },
                    "label": "Child Tickets Count",
                    "index": 6,
                    "resourceId": resource_id_tkt,
                    "retain": false,
                    "splitrows": false,
                    "primary": false,
                    "paragraphField": false,
                    "groupByColumn": false,
                    "sortColumn": false,
                    "selected": false,
                    "hyperLink": false,
                    "oneToManyCol": false
                  }
                ]
              },
              {
                "source": {
                  "applicationId": application_id,
                  "tenantId": tenant_id
                },
                "applicationId": application_id,
                "function": "COUNT",
                "reportId": 1,
                "resource": {
                  "id": resource_id_tkt,
                  "applicationId": application_id,
                  "label": "Tickets",
                  "physicalResource": {
                    "id": resource_id_tkt,
                    "name": "helpdesk_ticket"
                  },
                  "custom": false
                },
                "performanceMetric": false,
                "isSelected": false,
                "isDerived": false,
                "isCollapse": false,
                "label": "First Contact Resolution",
                "sortIndex": 3,
                "isHistoricOrTimeSpent": false,
                "nestedFilter": {
                  "filtersMap": {
                    "1": {
                      "attribute": {
                        "id": attribute_helper.fetch_attribute_id('First Contact Resolution Violated')['attributeId']
                      },
                      "operator": "IS",
                      "filterValue": {
                        "type": "SINGLE",
                        "value": "false"
                      },
                      "global": false,
                      "restricted": false
                    },
                    "2": {
                      "attribute": {
                        "id": attribute_helper.fetch_attribute_id('Resolved Date')['attributeId']
                      },
                      "operator": "DATE_RANGE_DIMENSION",
                      "global": false,
                      "restricted": false
                    }
                  },
                  "equation": "(1A2)",
                  "nestedFilterModule": "METRIC",
                  "updatable": true,
                  "empty": false
                },
                "configs": [
                  {
                    "association": {
                      "1": {
                        "id": attribute_helper.fetch_attribute_id('agent_id')['association_id']
                      }
                    },
                    "attribute": {
                      "id": attribute_helper.fetch_attribute_id('agent_id')['attributeId'],
                      "label": "Name",
                      "dataType": "String",
                      "resource": {
                        "id": resource_user_id,
                        "applicationId": application_id,
                        "label": "Users",
                        "physicalResource": {
                          "id": resource_user_id,
                          "name": "helpdesk_user"
                        },
                        "custom": false
                      },
                      "fetchCustom": false,
                      "type": "DIRECT",
                      "isHistoricOrTimeSpent": false,
                      "isCustom": false,
                      "dynamicFiltersSupported": [
                        "ME"
                      ],
                      "filterMandatory": false,
                      "searchEnabled": true,
                      "dependant": false,
                      "userDefined": false,
                      "enumerated": false,
                      "oneToManyCol": false
                    },
                    "label": "Name",
                    "index": 1,
                    "resourceId": resource_id_tkt,
                    "sortType": "asc",
                    "retain": false,
                    "splitrows": false,
                    "primary": false,
                    "paragraphField": false,
                    "groupByColumn": true,
                    "sortColumn": true,
                    "selected": false,
                    "hyperLink": false,
                    "oneToManyCol": false
                  },
                  {
                    "attribute": {
                      "id": attribute_helper.fetch_attribute_id('Last Updated Date')['attributeId'],
                      "label": "Last Updated Date",
                      "dataType": "Timestamp",
                      "resource": {
                        "id": resource_id_tkt,
                        "applicationId": application_id,
                        "label": "Tickets",
                        "physicalResource": {
                          "id": resource_id_tkt,
                          "name": "helpdesk_ticket"
                        },
                        "custom": false
                      },
                      "fetchCustom": false,
                      "type": "DIRECT",
                      "isHistoricOrTimeSpent": false,
                      "isCustom": false,
                      "filterMandatory": false,
                      "searchEnabled": false,
                      "dependant": false,
                      "userDefined": false,
                      "enumerated": false,
                      "oneToManyCol": false
                    },
                    "label": "Last Updated Date",
                    "index": 2,
                    "resourceId": resource_id_tkt,
                    "retain": false,
                    "splitrows": false,
                    "primary": false,
                    "paragraphField": false,
                    "groupByColumn": false,
                    "sortColumn": true,
                    "selected": false,
                    "hyperLink": false,
                    "oneToManyCol": false
                  },
                  {
                    "attribute": {
                      "id": attribute_helper.fetch_attribute_id('Urgency')['attributeId'],
                      "label": "Urgency",
                      "dataType": "String",
                      "resource": {
                        "id": resource_id_tkt,
                        "applicationId": application_id,
                        "label": "Tickets",
                        "physicalResource": {
                          "id": resource_id_tkt,
                          "name": "helpdesk_ticket"
                        },
                        "custom": false
                      },
                      "fetchCustom": false,
                      "type": "DIRECT",
                      "isHistoricOrTimeSpent": false,
                      "isCustom": false,
                      "filterMandatory": false,
                      "searchEnabled": false,
                      "dependant": false,
                      "userDefined": false,
                      "enumerated": true,
                      "oneToManyCol": false
                    },
                    "label": "Urgency",
                    "index": 3,
                    "resourceId": resource_id_tkt,
                    "retain": false,
                    "splitrows": false,
                    "primary": false,
                    "paragraphField": false,
                    "groupByColumn": false,
                    "sortColumn": false,
                    "selected": false,
                    "hyperLink": false,
                    "oneToManyCol": false
                  },
                  {
                    "attribute": {
                      "id": attribute_helper.fetch_attribute_id('First Response Date')['attributeId'],
                      "label": "First Response Date",
                      "dataType": "Timestamp",
                      "resource": {
                        "id": resource_id_tkt,
                        "applicationId": application_id,
                        "label": "Tickets",
                        "physicalResource": {
                          "id": resource_id_tkt,
                          "name": "helpdesk_ticket"
                        },
                        "custom": false
                      },
                      "fetchCustom": false,
                      "type": "DIRECT",
                      "isHistoricOrTimeSpent": false,
                      "isCustom": false,
                      "filterMandatory": false,
                      "searchEnabled": false,
                      "dependant": false,
                      "userDefined": false,
                      "enumerated": false,
                      "oneToManyCol": false
                    },
                    "label": "First Response Date",
                    "index": 4,
                    "resourceId": resource_id_tkt,
                    "retain": false,
                    "splitrows": false,
                    "primary": false,
                    "paragraphField": false,
                    "groupByColumn": false,
                    "sortColumn": false,
                    "selected": false,
                    "hyperLink": false,
                    "oneToManyCol": false
                  },
                  {
                    "attribute": {
                      "id": attribute_helper.fetch_attribute_id('Item Category')['attributeId'],
                      "label": "Item Category",
                      "dataType": "String",
                      "resource": {
                        "id": resource_id_tkt,
                        "applicationId": application_id,
                        "label": "Tickets",
                        "physicalResource": {
                          "id": resource_id_tkt,
                          "name": "helpdesk_ticket"
                        },
                        "custom": false
                      },
                      "fetchCustom": false,
                      "type": "DIRECT",
                      "isHistoricOrTimeSpent": false,
                      "isCustom": false,
                      "filterMandatory": false,
                      "searchEnabled": false,
                      "dependant": false,
                      "userDefined": false,
                      "enumerated": true,
                      "oneToManyCol": false
                    },
                    "label": "Item Category",
                    "index": 5,
                    "resourceId": resource_id_tkt,
                    "retain": false,
                    "splitrows": false,
                    "primary": false,
                    "paragraphField": false,
                    "groupByColumn": false,
                    "sortColumn": false,
                    "selected": false,
                    "hyperLink": false,
                    "oneToManyCol": false
                  },
                  {
                    "attribute": {
                      "id": attribute_helper.fetch_attribute_id('Child Tickets Count')['attributeId'],
                      "label": "Child Tickets Count",
                      "dataType": "Integer",
                      "resource": {
                        "id": resource_id_tkt,
                        "applicationId": application_id,
                        "label": "Tickets",
                        "physicalResource": {
                          "id": resource_id_tkt,
                          "name": "helpdesk_ticket"
                        },
                        "custom": false
                      },
                      "fetchCustom": false,
                      "type": "DIRECT",
                      "isHistoricOrTimeSpent": false,
                      "isCustom": false,
                      "filterMandatory": false,
                      "searchEnabled": false,
                      "dependant": false,
                      "userDefined": false,
                      "enumerated": false,
                      "oneToManyCol": false
                    },
                    "label": "Child Tickets Count",
                    "index": 6,
                    "resourceId": resource_id_tkt,
                    "retain": false,
                    "splitrows": false,
                    "primary": false,
                    "paragraphField": false,
                    "groupByColumn": false,
                    "sortColumn": false,
                    "selected": false,
                    "hyperLink": false,
                    "oneToManyCol": false
                  }
                ]
              },
              {
                "source": {
                  "applicationId": application_id,
                  "tenantId": tenant_id
                },
                "applicationId": application_id,
                "function": "AVG",
                "selectColumn": {
                  "id": attribute_helper.fetch_attribute_id('First Response Time in Bhrs')['attributeId'],
                  "label": "First Response Time in Bhrs",
                  "dataType": "Long",
                  "attributeTypeValue": 15,
                  "measureUnit": "MILLISECONDS",
                  "resource": {
                    "id": resource_id_tkt,
                    "applicationId": application_id,
                    "label": "Tickets",
                    "physicalResource": {
                      "id": resource_id_tkt,
                      "name": "helpdesk_ticket"
                    },
                    "custom": false
                  },
                  "fetchCustom": false,
                  "type": "DIRECT",
                  "isHistoricOrTimeSpent": false,
                  "isCustom": false,
                  "filterMandatory": false,
                  "searchEnabled": false,
                  "dependant": false,
                  "userDefined": false,
                  "enumerated": false,
                  "oneToManyCol": false
                },
                "reportId": 1,
                "resource": {
                  "id": resource_id_tkt,
                  "applicationId": application_id,
                  "label": "Tickets",
                  "physicalResource": {
                    "id": resource_id_tkt,
                    "name": "helpdesk_ticket"
                  },
                  "custom": false
                },
                "performanceMetric": false,
                "isSelected": false,
                "isDerived": false,
                "isCollapse": false,
                "label": "Average First Response Time in Bhrs",
                "sortIndex": 4,
                "isHistoricOrTimeSpent": false,
                "nestedFilter": {
                  "filtersMap": {
                    "1": {
                      "attribute": {
                        "id": attribute_helper.fetch_attribute_id('First Response Date')['attributeId']
                      },
                      "operator": "DATE_RANGE_DIMENSION",
                      "global": false,
                      "restricted": false
                    }
                  },
                  "equation": "(1)",
                  "nestedFilterModule": "METRIC",
                  "updatable": true,
                  "empty": false
                },
                "configs": [
                  {
                    "association": {
                      "1": {
                        "id": attribute_helper.fetch_attribute_id('agent_id')['association_id']
                      }
                    },
                    "attribute": {
                      "id": attribute_helper.fetch_attribute_id('agent_id')['attributeId'],
                      "label": "Name",
                      "dataType": "String",
                      "resource": {
                        "id": resource_user_id,
                        "applicationId": application_id,
                        "label": "Users",
                        "physicalResource": {
                          "id": resource_user_id,
                          "name": "helpdesk_user"
                        },
                        "custom": false
                      },
                      "fetchCustom": false,
                      "type": "DIRECT",
                      "isHistoricOrTimeSpent": false,
                      "isCustom": false,
                      "dynamicFiltersSupported": [
                        "ME"
                      ],
                      "filterMandatory": false,
                      "searchEnabled": true,
                      "dependant": false,
                      "userDefined": false,
                      "enumerated": false,
                      "oneToManyCol": false
                    },
                    "label": "Name",
                    "index": 1,
                    "resourceId": resource_id_tkt,
                    "sortType": "asc",
                    "retain": false,
                    "splitrows": false,
                    "primary": false,
                    "paragraphField": false,
                    "groupByColumn": true,
                    "sortColumn": true,
                    "selected": false,
                    "hyperLink": false,
                    "oneToManyCol": false
                  },
                  {
                    "attribute": {
                      "id": attribute_helper.fetch_attribute_id('First Response Date')['attributeId'],
                      "label": "First Response Date",
                      "dataType": "Timestamp",
                      "resource": {
                        "id": resource_id_tkt,
                        "applicationId": application_id,
                        "label": "Tickets",
                        "physicalResource": {
                          "id": resource_id_tkt,
                          "name": "helpdesk_ticket"
                        },
                        "custom": false
                      },
                      "fetchCustom": false,
                      "type": "DIRECT",
                      "isHistoricOrTimeSpent": false,
                      "isCustom": false,
                      "filterMandatory": false,
                      "searchEnabled": false,
                      "dependant": false,
                      "userDefined": false,
                      "enumerated": false,
                      "oneToManyCol": false
                    },
                    "label": "First Response Date",
                    "index": 2,
                    "resourceId": resource_id_tkt,
                    "retain": false,
                    "splitrows": false,
                    "primary": false,
                    "paragraphField": false,
                    "groupByColumn": false,
                    "sortColumn": false,
                    "selected": false,
                    "hyperLink": false,
                    "oneToManyCol": false
                  },
                  {
                    "attribute": {
                      "id": attribute_helper.fetch_attribute_id('ID')['attributeId'],
                      "label": "ID",
                      "dataType": "String",
                      "resource": {
                        "id": resource_id_tkt,
                        "applicationId": application_id,
                        "label": "Tickets",
                        "physicalResource": {
                          "id": resource_id_tkt,
                          "name": "helpdesk_ticket"
                        },
                        "custom": false
                      },
                      "fetchCustom": false,
                      "type": "DIRECT",
                      "isHistoricOrTimeSpent": false,
                      "isCustom": false,
                      "filterMandatory": false,
                      "searchEnabled": true,
                      "dependant": false,
                      "userDefined": false,
                      "enumerated": false,
                      "oneToManyCol": false
                    },
                    "label": "ID",
                    "index": 3,
                    "resourceId": resource_id_tkt,
                    "retain": false,
                    "splitrows": false,
                    "primary": false,
                    "paragraphField": false,
                    "groupByColumn": false,
                    "sortColumn": false,
                    "selected": false,
                    "hyperLink": true,
                    "oneToManyCol": false
                  },
                  {
                    "attribute": {
                      "id": attribute_helper.fetch_attribute_id('First Response Time in Chrs')['attributeId'],
                      "label": "First Response Time in Chrs",
                      "dataType": "Long",
                      "attributeTypeValue": 15,
                      "measureUnit": "MILLISECONDS",
                      "resource": {
                        "id": resource_id_tkt,
                        "applicationId": application_id,
                        "label": "Tickets",
                        "physicalResource": {
                          "id": resource_id_tkt,
                          "name": "helpdesk_ticket"
                        },
                        "custom": false
                      },
                      "fetchCustom": false,
                      "type": "DIRECT",
                      "isHistoricOrTimeSpent": false,
                      "isCustom": false,
                      "filterMandatory": false,
                      "searchEnabled": false,
                      "dependant": false,
                      "userDefined": false,
                      "enumerated": false,
                      "oneToManyCol": false
                    },
                    "label": "First Response Time in Chrs",
                    "index": 4,
                    "resourceId": resource_id_tkt,
                    "retain": false,
                    "splitrows": false,
                    "primary": false,
                    "paragraphField": false,
                    "groupByColumn": false,
                    "sortColumn": false,
                    "selected": false,
                    "hyperLink": false,
                    "oneToManyCol": false
                  },
                  {
                    "attribute": {
                      "id": attribute_helper.fetch_attribute_id('First Response Time in Bhrs')['attributeId'],
                      "label": "First Response Time in Bhrs",
                      "dataType": "Long",
                      "attributeTypeValue": 15,
                      "measureUnit": "MILLISECONDS",
                      "resource": {
                        "id": resource_id_tkt,
                        "applicationId": application_id,
                        "label": "Tickets",
                        "physicalResource": {
                          "id": resource_id_tkt,
                          "name": "helpdesk_ticket"
                        },
                        "custom": false
                      },
                      "fetchCustom": false,
                      "type": "DIRECT",
                      "isHistoricOrTimeSpent": false,
                      "isCustom": false,
                      "filterMandatory": false,
                      "searchEnabled": false,
                      "dependant": false,
                      "userDefined": false,
                      "enumerated": false,
                      "oneToManyCol": false
                    },
                    "label": "First Response Time in Bhrs",
                    "index": 5,
                    "resourceId": resource_id_tkt,
                    "retain": false,
                    "splitrows": false,
                    "primary": false,
                    "paragraphField": false,
                    "groupByColumn": false,
                    "sortColumn": false,
                    "selected": false,
                    "hyperLink": false,
                    "oneToManyCol": false
                  },
                  {
                    "attribute": {
                      "id": attribute_helper.fetch_attribute_id('First Contact Resolution Violated')['attributeId'],
                      "label": "First Contact Resolution Violated",
                      "dataType": "Boolean",
                      "resource": {
                        "id": resource_id_tkt,
                        "applicationId": application_id,
                        "label": "Tickets",
                        "physicalResource": {
                          "id": resource_id_tkt,
                          "name": "helpdesk_ticket"
                        },
                        "custom": false
                      },
                      "fetchCustom": false,
                      "type": "DIRECT",
                      "isHistoricOrTimeSpent": false,
                      "isCustom": false,
                      "filterMandatory": false,
                      "searchEnabled": false,
                      "dependant": false,
                      "userDefined": false,
                      "enumerated": true,
                      "oneToManyCol": false
                    },
                    "label": "First Contact Resolution Violated",
                    "index": 6,
                    "resourceId": resource_id_tkt,
                    "retain": false,
                    "splitrows": false,
                    "primary": false,
                    "paragraphField": false,
                    "groupByColumn": false,
                    "sortColumn": false,
                    "selected": false,
                    "hyperLink": false,
                    "oneToManyCol": false
                  }
                ]
              },
              {
                "id": 2310809,
                "source": {
                  "applicationId": application_id,
                  "tenantId": tenant_id
                },
                "applicationId": application_id,
                "function": "AVG",
                "selectColumn": {
                  "id": attribute_helper.fetch_attribute_id('Avg Response Time in Bhrs')['attributeId'],
                  "label": "Avg Response Time in Bhrs",
                  "dataType": "Long",
                  "attributeTypeValue": 15,
                  "measureUnit": "MILLISECONDS",
                  "resource": {
                    "id": resource_id_tkt,
                    "applicationId": application_id,
                    "label": "Tickets",
                    "physicalResource": {
                      "id": resource_id_tkt,
                      "name": "helpdesk_ticket"
                    },
                    "custom": false
                  },
                  "fetchCustom": false,
                  "type": "DIRECT",
                  "isHistoricOrTimeSpent": false,
                  "isCustom": false,
                  "filterMandatory": false,
                  "searchEnabled": false,
                  "dependant": false,
                  "userDefined": false,
                  "enumerated": false,
                  "oneToManyCol": false
                },
                "reportId": 1,
                "resource": {
                  "id": resource_id_tkt,
                  "applicationId": application_id,
                  "label": "Tickets",
                  "physicalResource": {
                    "id": resource_id_tkt,
                    "name": "helpdesk_ticket"
                  },
                  "custom": false
                },
                "performanceMetric": false,
                "isSelected": true,
                "isDerived": false,
                "isCollapse": false,
                "label": "Average Response Time",
                "sortIndex": 5,
                "isHistoricOrTimeSpent": false,
                "nestedFilter": {
                  "filtersMap": {
                    "1": {
                      "attribute": {
                        "id": attribute_helper.fetch_attribute_id('Resolved Date')['attributeId']
                      },
                      "operator": "DATE_RANGE_DIMENSION",
                      "global": false,
                      "restricted": false
                    }
                  },
                  "equation": "(1)",
                  "nestedFilterModule": "METRIC",
                  "updatable": true,
                  "empty": false
                },
                "configs": [
                  {
                    "association": {
                      "1": {
                        "id": attribute_helper.fetch_attribute_id('agent_id')['association_id']
                      }
                    },
                    "attribute": {
                      "id": attribute_helper.fetch_attribute_id('agent_id')['attributeId'],
                      "label": "Name",
                      "dataType": "String",
                      "resource": {
                        "id": resource_user_id,
                        "applicationId": application_id,
                        "label": "Users",
                        "physicalResource": {
                          "id": resource_user_id,
                          "name": "helpdesk_user"
                        },
                        "custom": false
                      },
                      "fetchCustom": false,
                      "type": "DIRECT",
                      "isHistoricOrTimeSpent": false,
                      "isCustom": false,
                      "dynamicFiltersSupported": [
                        "ME"
                      ],
                      "filterMandatory": false,
                      "searchEnabled": true,
                      "dependant": false,
                      "userDefined": false,
                      "enumerated": false,
                      "oneToManyCol": false
                    },
                    "label": "Name",
                    "index": 1,
                    "resourceId": resource_id_tkt,
                    "sortType": "asc",
                    "retain": false,
                    "splitrows": false,
                    "primary": false,
                    "paragraphField": false,
                    "groupByColumn": true,
                    "sortColumn": true,
                    "selected": false,
                    "hyperLink": false,
                    "oneToManyCol": false
                  },
                  {
                    "attribute": {
                      "id": attribute_helper.fetch_attribute_id('ID')['attributeId'],
                      "label": "ID",
                      "dataType": "String",
                      "resource": {
                        "id": resource_id_tkt,
                        "applicationId": application_id,
                        "label": "Tickets",
                        "physicalResource": {
                          "id": resource_id_tkt,
                          "name": "helpdesk_ticket"
                        },
                        "custom": false
                      },
                      "fetchCustom": false,
                      "type": "DIRECT",
                      "isHistoricOrTimeSpent": false,
                      "isCustom": false,
                      "filterMandatory": false,
                      "searchEnabled": true,
                      "dependant": false,
                      "userDefined": false,
                      "enumerated": false,
                      "oneToManyCol": false
                    },
                    "label": "ID",
                    "index": 2,
                    "resourceId": resource_id_tkt,
                    "retain": false,
                    "splitrows": false,
                    "primary": false,
                    "paragraphField": false,
                    "groupByColumn": false,
                    "sortColumn": false,
                    "selected": false,
                    "hyperLink": true,
                    "oneToManyCol": false
                  },
                  {
                    "attribute": {
                      "id": attribute_helper.fetch_attribute_id('Avg Response Time in Bhrs')['attributeId'],
                      "label": "Avg Response Time in Bhrs",
                      "dataType": "Long",
                      "attributeTypeValue": 15,
                      "measureUnit": "MILLISECONDS",
                      "resource": {
                        "id": resource_id_tkt,
                        "applicationId": application_id,
                        "label": "Tickets",
                        "physicalResource": {
                          "id": resource_id_tkt,
                          "name": "helpdesk_ticket"
                        },
                        "custom": false
                      },
                      "fetchCustom": false,
                      "type": "DIRECT",
                      "isHistoricOrTimeSpent": false,
                      "isCustom": false,
                      "filterMandatory": false,
                      "searchEnabled": false,
                      "dependant": false,
                      "userDefined": false,
                      "enumerated": false,
                      "oneToManyCol": false
                    },
                    "label": "Avg Response Time in Bhrs",
                    "index": 3,
                    "resourceId": resource_id_tkt,
                    "retain": false,
                    "splitrows": false,
                    "primary": false,
                    "paragraphField": false,
                    "groupByColumn": false,
                    "sortColumn": false,
                    "selected": false,
                    "hyperLink": false,
                    "oneToManyCol": false
                  },
                  {
                    "attribute": {
                      "id": attribute_helper.fetch_attribute_id('Avg Response Time')['attributeId'],
                      "label": "Avg Response Time",
                      "dataType": "Long",
                      "attributeTypeValue": 15,
                      "measureUnit": "MILLISECONDS",
                      "resource": {
                        "id": resource_id_tkt,
                        "applicationId": application_id,
                        "label": "Tickets",
                        "physicalResource": {
                          "id": resource_id_tkt,
                          "name": "helpdesk_ticket"
                        },
                        "custom": false
                      },
                      "fetchCustom": false,
                      "type": "DIRECT",
                      "isHistoricOrTimeSpent": false,
                      "isCustom": false,
                      "filterMandatory": false,
                      "searchEnabled": false,
                      "dependant": false,
                      "userDefined": false,
                      "enumerated": false,
                      "oneToManyCol": false
                    },
                    "label": "Avg Response Time",
                    "index": 4,
                    "resourceId": resource_id_tkt,
                    "retain": false,
                    "splitrows": false,
                    "primary": false,
                    "paragraphField": false,
                    "groupByColumn": false,
                    "sortColumn": false,
                    "selected": false,
                    "hyperLink": false,
                    "oneToManyCol": false
                  }
                ]
              },
              {
                "source": {
                  "applicationId": application_id,
                  "tenantId": tenant_id
                },
                "applicationId": application_id,
                "function": "AVG",
                "selectColumn": {
                  "id": attribute_helper.fetch_attribute_id('Resolution Time in Bhrs')['attributeId'],
                  "label": "Resolution Time in Bhrs",
                  "dataType": "Long",
                  "attributeTypeValue": 15,
                  "measureUnit": "MILLISECONDS",
                  "resource": {
                    "id": resource_id_tkt,
                    "applicationId": application_id,
                    "label": "Tickets",
                    "physicalResource": {
                      "id": resource_id_tkt,
                      "name": "helpdesk_ticket"
                    },
                    "custom": false
                  },
                  "fetchCustom": false,
                  "type": "DIRECT",
                  "isHistoricOrTimeSpent": false,
                  "isCustom": false,
                  "filterMandatory": false,
                  "searchEnabled": false,
                  "dependant": false,
                  "userDefined": false,
                  "enumerated": false,
                  "oneToManyCol": false
                },
                "reportId": 1,
                "resource": {
                  "id": resource_id_tkt,
                  "applicationId": application_id,
                  "label": "Tickets",
                  "physicalResource": {
                    "id": resource_id_tkt,
                    "name": "helpdesk_ticket"
                  },
                  "custom": false
                },
                "performanceMetric": false,
                "isSelected": false,
                "isDerived": false,
                "isCollapse": false,
                "label": "Average Resolution Time",
                "sortIndex": 6,
                "isHistoricOrTimeSpent": false,
                "nestedFilter": {
                  "filtersMap": {
                    "1": {
                      "attribute": {
                        "id": attribute_helper.fetch_attribute_id('Resolved Date')['attributeId']
                      },
                      "operator": "DATE_RANGE_DIMENSION",
                      "global": false,
                      "restricted": false
                    },
                    "2": {
                      "attribute": {
                        "id": attribute_helper.fetch_attribute_id('Status')['attributeId']
                      },
                      "operator": "INCLUDES",
                      "filterValue": {
                        "type": "LIST",
                        "value": %w[Resolved Closed]
                      },
                      "global": false,
                      "restricted": false
                    }
                  },
                  "equation": "(1A2)",
                  "nestedFilterModule": "METRIC",
                  "updatable": true,
                  "empty": false
                },
                "configs": [
                  {
                    "association": {
                      "1": {
                        "id": attribute_helper.fetch_attribute_id('agent_id')['association_id']
                      }
                    },
                    "attribute": {
                      "id": attribute_helper.fetch_attribute_id('agent_id')['attributeId'],
                      "label": "Name",
                      "dataType": "String",
                      "resource": {
                        "id": resource_user_id,
                        "applicationId": application_id,
                        "label": "Users",
                        "physicalResource": {
                          "id": resource_user_id,
                          "name": "helpdesk_user"
                        },
                        "custom": false
                      },
                      "fetchCustom": false,
                      "type": "DIRECT",
                      "isHistoricOrTimeSpent": false,
                      "isCustom": false,
                      "dynamicFiltersSupported": [
                        "ME"
                      ],
                      "filterMandatory": false,
                      "searchEnabled": true,
                      "dependant": false,
                      "userDefined": false,
                      "enumerated": false,
                      "oneToManyCol": false
                    },
                    "label": "Name",
                    "index": 1,
                    "resourceId": resource_id_tkt,
                    "sortType": "asc",
                    "retain": false,
                    "splitrows": false,
                    "primary": false,
                    "paragraphField": false,
                    "groupByColumn": true,
                    "sortColumn": true,
                    "selected": false,
                    "hyperLink": false,
                    "oneToManyCol": false
                  },
                  {
                    "attribute": {
                      "id": attribute_helper.fetch_attribute_id('Last Updated Date')['attributeId'],
                      "label": "Last Updated Date",
                      "dataType": "Timestamp",
                      "resource": {
                        "id": resource_id_tkt,
                        "applicationId": application_id,
                        "label": "Tickets",
                        "physicalResource": {
                          "id": resource_id_tkt,
                          "name": "helpdesk_ticket"
                        },
                        "custom": false
                      },
                      "fetchCustom": false,
                      "type": "DIRECT",
                      "isHistoricOrTimeSpent": false,
                      "isCustom": false,
                      "filterMandatory": false,
                      "searchEnabled": false,
                      "dependant": false,
                      "userDefined": false,
                      "enumerated": false,
                      "oneToManyCol": false
                    },
                    "label": "Last Updated Date",
                    "index": 2,
                    "resourceId": resource_id_tkt,
                    "retain": false,
                    "splitrows": false,
                    "primary": false,
                    "paragraphField": false,
                    "groupByColumn": false,
                    "sortColumn": true,
                    "selected": false,
                    "hyperLink": false,
                    "oneToManyCol": false
                  },
                  {
                    "attribute": {
                      "id": attribute_helper.fetch_attribute_id('Urgency')['attributeId'],
                      "label": "Urgency",
                      "dataType": "String",
                      "resource": {
                        "id": resource_id_tkt,
                        "applicationId": application_id,
                        "label": "Tickets",
                        "physicalResource": {
                          "id": resource_id_tkt,
                          "name": "helpdesk_ticket"
                        },
                        "custom": false
                      },
                      "fetchCustom": false,
                      "type": "DIRECT",
                      "isHistoricOrTimeSpent": false,
                      "isCustom": false,
                      "filterMandatory": false,
                      "searchEnabled": false,
                      "dependant": false,
                      "userDefined": false,
                      "enumerated": true,
                      "oneToManyCol": false
                    },
                    "label": "Urgency",
                    "index": 3,
                    "resourceId": resource_id_tkt,
                    "retain": false,
                    "splitrows": false,
                    "primary": false,
                    "paragraphField": false,
                    "groupByColumn": false,
                    "sortColumn": false,
                    "selected": false,
                    "hyperLink": false,
                    "oneToManyCol": false
                  },
                  {
                    "attribute": {
                      "id": attribute_helper.fetch_attribute_id('First Response Date')['attributeId'],
                      "label": "First Response Date",
                      "dataType": "Timestamp",
                      "resource": {
                        "id": resource_id_tkt,
                        "applicationId": application_id,
                        "label": "Tickets",
                        "physicalResource": {
                          "id": resource_id_tkt,
                          "name": "helpdesk_ticket"
                        },
                        "custom": false
                      },
                      "fetchCustom": false,
                      "type": "DIRECT",
                      "isHistoricOrTimeSpent": false,
                      "isCustom": false,
                      "filterMandatory": false,
                      "searchEnabled": false,
                      "dependant": false,
                      "userDefined": false,
                      "enumerated": false,
                      "oneToManyCol": false
                    },
                    "label": "First Response Date",
                    "index": 4,
                    "resourceId": resource_id_tkt,
                    "retain": false,
                    "splitrows": false,
                    "primary": false,
                    "paragraphField": false,
                    "groupByColumn": false,
                    "sortColumn": false,
                    "selected": false,
                    "hyperLink": false,
                    "oneToManyCol": false
                  },
                  {
                    "attribute": {
                      "id": attribute_helper.fetch_attribute_id('Item Category')['attributeId'],
                      "label": "Item Category",
                      "dataType": "String",
                      "resource": {
                        "id": resource_id_tkt,
                        "applicationId": application_id,
                        "label": "Tickets",
                        "physicalResource": {
                          "id": resource_id_tkt,
                          "name": "helpdesk_ticket"
                        },
                        "custom": false
                      },
                      "fetchCustom": false,
                      "type": "DIRECT",
                      "isHistoricOrTimeSpent": false,
                      "isCustom": false,
                      "filterMandatory": false,
                      "searchEnabled": false,
                      "dependant": false,
                      "userDefined": false,
                      "enumerated": true,
                      "oneToManyCol": false
                    },
                    "label": "Item Category",
                    "index": 5,
                    "resourceId": resource_id_tkt,
                    "retain": false,
                    "splitrows": false,
                    "primary": false,
                    "paragraphField": false,
                    "groupByColumn": false,
                    "sortColumn": false,
                    "selected": false,
                    "hyperLink": false,
                    "oneToManyCol": false
                  },
                  {
                    "attribute": {
                      "id": attribute_helper.fetch_attribute_id('Child Tickets Count')['attributeId'],
                      "label": "Child Tickets Count",
                      "dataType": "Integer",
                      "resource": {
                        "id": resource_id_tkt,
                        "applicationId": application_id,
                        "label": "Tickets",
                        "physicalResource": {
                          "id": resource_id_tkt,
                          "name": "helpdesk_ticket"
                        },
                        "custom": false
                      },
                      "fetchCustom": false,
                      "type": "DIRECT",
                      "isHistoricOrTimeSpent": false,
                      "isCustom": false,
                      "filterMandatory": false,
                      "searchEnabled": false,
                      "dependant": false,
                      "userDefined": false,
                      "enumerated": false,
                      "oneToManyCol": false
                    },
                    "label": "Child Tickets Count",
                    "index": 6,
                    "resourceId": resource_id_tkt,
                    "retain": false,
                    "splitrows": false,
                    "primary": false,
                    "paragraphField": false,
                    "groupByColumn": false,
                    "sortColumn": false,
                    "selected": false,
                    "hyperLink": false,
                    "oneToManyCol": false
                  },
                  {
                    "attribute": {
                      "id": attribute_helper.fetch_attribute_id('Resolution Time in Bhrs')['attributeId'],
                      "label": "Resolution Time in Bhrs",
                      "dataType": "Long",
                      "attributeTypeValue": 15,
                      "measureUnit": "MILLISECONDS",
                      "resource": {
                        "id": resource_id_tkt,
                        "applicationId": application_id,
                        "label": "Tickets",
                        "physicalResource": {
                          "id": resource_id_tkt,
                          "name": "helpdesk_ticket"
                        },
                        "custom": false
                      },
                      "fetchCustom": false,
                      "type": "DIRECT",
                      "isHistoricOrTimeSpent": false,
                      "isCustom": false,
                      "filterMandatory": false,
                      "searchEnabled": false,
                      "dependant": false,
                      "userDefined": false,
                      "enumerated": false,
                      "oneToManyCol": false
                    },
                    "label": "Resolution Time in Bhrs",
                    "index": 7,
                    "resourceId": resource_id_tkt,
                    "retain": false,
                    "splitrows": false,
                    "primary": false,
                    "paragraphField": false,
                    "groupByColumn": false,
                    "sortColumn": false,
                    "selected": false,
                    "hyperLink": false,
                    "oneToManyCol": false
                  },
                  {
                    "attribute": {
                      "id": attribute_helper.fetch_attribute_id('ID')['attributeId'],
                      "label": "ID",
                      "dataType": "String",
                      "resource": {
                        "id": resource_id_tkt,
                        "applicationId": application_id,
                        "label": "Tickets",
                        "physicalResource": {
                          "id": resource_id_tkt,
                          "name": "helpdesk_ticket"
                        },
                        "custom": false
                      },
                      "fetchCustom": false,
                      "type": "DIRECT",
                      "isHistoricOrTimeSpent": false,
                      "isCustom": false,
                      "filterMandatory": false,
                      "searchEnabled": true,
                      "dependant": false,
                      "userDefined": false,
                      "enumerated": false,
                      "oneToManyCol": false
                    },
                    "label": "ID",
                    "index": 8,
                    "resourceId": resource_id_tkt,
                    "retain": false,
                    "splitrows": false,
                    "primary": false,
                    "paragraphField": false,
                    "groupByColumn": false,
                    "sortColumn": false,
                    "selected": false,
                    "hyperLink": true,
                    "oneToManyCol": false
                  }
                ]
              }
            ],
            "sortLimit": 0,
            "interactiveConfig": [],
            "nestedFilter": {},
            "groupBy": [
              {
                "attribute": {
                  "id": attribute_helper.fetch_attribute_id('group_id')['attributeId']
                },
                "association": {
                  "1": {
                    "id": attribute_helper.fetch_attribute_id('group_id')['association_id']
                  }
                }
              }
            ],
            "searchWidgetEnabled": false,
            "widgetSubscribes": []
          }
        ],
        "name": "Tickets Report: Group Ticket Summary",
        "isPublic": false,
        "description": {
          blocks: [
            {
              key: 'd8mml',
              text: description,
              type: 'unstyled',
              depth: 0,
              inlineStyleRanges: [],
              entityRanges: [],
              data: {}
            }
          ],
          entityMap: {},
          showDescription: true
        },
        "ownedBy": {
          "existingParentUserId": user.id,
          "newParentUserId": user.id,
          "firstName": user.first_name,
          "lastName": user.last_name,
          "email": user.email,
          "language": user.language,
          "timeZone": Export::CustomReports::Helpers::TimeZoneHelper.analytics_time_zone(user)
        },
        "resourceId": resource_id_tkt,
        "layout": [
          {
            "title": "Group Ticket Summary",
            "reportIds": [
              {
                "id": 1
              }
            ],
            "layout": [
              {
                "i": "1",
                "x": 0,
                "y": 0,
                "w": 12,
                "h": 12
              }
            ],
            "layoutMode": {
              "mode": "Landscape",
              "aspectRatio": {
                "width": 16,
                "height": 9
              },
              "gridMode": "SHOW_GRID_ON_SNAP"
            },
            "applyDateRangeDimensionToPageReports": true
          }
        ],
        "nestedFilter": {
          "filtersMap": {
            "1": {
              "attribute": {
                "id": attribute_helper.fetch_attribute_id('Date Range')['attributeId']
              },
              "operator": "IN_THE_LAST",
              "filterValue": {
                "type": "TIMEDURATION",
                "value": 30,
                "unit": "DAYS"
              },
              "global": false,
              "restricted": false
            }
          },
          "equation": "(1)",
          "nestedFilterModule": "REPORTGROUP",
          "updatable": true,
          "empty": false
        }
      }
    end
  end
end
