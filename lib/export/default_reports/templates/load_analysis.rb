# frozen_string_literal: true
class Export::DefaultReports::Templates::LoadAnalysis
  class << self
    def payload(user, attribute_helper, _report_type)
      base_payload(user, attribute_helper, 'Analyse the workload on your agents and see how they fared at handling it')
    end

    private

    def base_payload(user, attribute_helper, description)
      resource_id_tkt = attribute_helper.fetch_resource_id('helpdesk_ticket')
      application_id = Export::CustomReports::Constants::Common::ANALYTIC_APPLICATION_ID
      tenant_id = Account.current.id

      {
        "widgets": [
          {
            "existingId": 1,
            "title": "Tickets By Time of Arrival",
            "widgetType": "REPORT",
            "type": "CUSTOMIZED",
            "resourceId": resource_id_tkt,
            "chartType": "grouped_bar",
            "measureUnit": "HOURS",
            "metrics": [
              {
                "id": 2312072,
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
                "label": "Tickets Received",
                "sortIndex": 1,
                "isHistoricOrTimeSpent": false,
                "nestedFilter": {
                  "filtersMap": {
                    "1": {
                      "attribute": {
                        "id": attribute_helper.fetch_attribute_id('Created Date')['attributeId']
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
                    "attribute": {
                      "id": attribute_helper.fetch_attribute_id('Created Date')['attributeId'],
                      "label": "Created Date",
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
                    "label": "Created Date",
                    "index": 1,
                    "resourceId": resource_id_tkt,
                    "sortType": "asc",
                    "retain": false,
                    "splitrows": false,
                    "primary": false,
                    "paragraphField": false,
                    "groupByColumn": true,
                    "sortColumn": true,
                    "oneToManyCol": false,
                    "hyperLink": false,
                    "selected": false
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
                    "sortColumn": false,
                    "oneToManyCol": false,
                    "hyperLink": false,
                    "selected": false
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
                    "oneToManyCol": false,
                    "hyperLink": false,
                    "selected": false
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
                    "oneToManyCol": false,
                    "hyperLink": false,
                    "selected": false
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
                    "oneToManyCol": false,
                    "hyperLink": false,
                    "selected": false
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
                    "oneToManyCol": false,
                    "hyperLink": false,
                    "selected": false
                  }
                ]
              },
              {
                "id": 2312073,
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
                "sortIndex": 2,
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
                    "attribute": {
                      "id": attribute_helper.fetch_attribute_id('Created Date')['attributeId'],
                      "label": "Created Date",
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
                    "label": "Created Date",
                    "index": 1,
                    "resourceId": resource_id_tkt,
                    "sortType": "asc",
                    "retain": false,
                    "splitrows": false,
                    "primary": false,
                    "paragraphField": false,
                    "groupByColumn": true,
                    "sortColumn": true,
                    "oneToManyCol": false,
                    "hyperLink": false,
                    "selected": false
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
                    "sortColumn": false,
                    "oneToManyCol": false,
                    "hyperLink": false,
                    "selected": false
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
                    "oneToManyCol": false,
                    "hyperLink": false,
                    "selected": false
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
                    "oneToManyCol": false,
                    "hyperLink": false,
                    "selected": false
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
                    "oneToManyCol": false,
                    "hyperLink": false,
                    "selected": false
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
                    "oneToManyCol": false,
                    "hyperLink": false,
                    "selected": false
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
                  "id": attribute_helper.fetch_attribute_id('Date Range')['attributeId']
                },
                "unit": "HOUR_OF_THE_DAY"
              }
            ],
            "searchWidgetEnabled": false,
            "widgetSubscribes": []
          },
          {
            "existingId": 2,
            "title": "Tickets Received vs Resolved vs Backlog",
            "widgetType": "REPORT",
            "type": "CUSTOMIZED",
            "resourceId": resource_id_tkt,
            "chartType": "line",
            "measureUnit": "HOURS",
            "metrics": [
              {
                "id": 2312109,
                "source": {
                  "applicationId": application_id,
                  "tenantId": tenant_id
                },
                "applicationId": application_id,
                "function": "COUNT",
                "reportId": 2,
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
                "label": "Received tickets",
                "sortIndex": 1,
                "isHistoricOrTimeSpent": false,
                "nestedFilter": {
                  "filtersMap": {
                    "1": {
                      "attribute": {
                        "id": attribute_helper.fetch_attribute_id('Created Date')['attributeId']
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
                "configs": []
              },
              {
                "id": 2312110,
                "source": {
                  "applicationId": application_id,
                  "tenantId": tenant_id
                },
                "applicationId": application_id,
                "function": "COUNT",
                "reportId": 2,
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
                "label": "Resolved Tickets",
                "sortIndex": 2,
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
                        "value": %w[
                          Resolved
                          Closed
                        ]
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
                "configs": []
              },
              {
                "id": 2312111,
                "source": {
                  "applicationId": application_id,
                  "tenantId": tenant_id
                },
                "applicationId": application_id,
                "function": "COUNT",
                "reportId": 2,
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
                "label": "Backlog Tickets",
                "sortIndex": 3,
                "isHistoricOrTimeSpent": false,
                "selectColumn": Export::DefaultReports::CommonMeta::Attributes.backlog_tickets_select_column(attribute_helper, resource_id_tkt, application_id),
                "nestedFilter": {
                  "filtersMap": {
                    "1": {
                      "attribute": {
                        "id": attribute_helper.fetch_attribute_id('Time Period')['attributeId'],
                      },
                      "operator": 'IN_THE_LAST',
                      "filterValue": {
                        "type": 'TIMEDURATION',
                        "value": 10,
                        "unit": 'YEARS'
                      },
                    },
                    "2": {
                      "attribute": {
                        "id": attribute_helper.fetch_attribute_id('Time Period')['attributeId']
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
                "configs": []
              }
            ],
            "sortLimit": 0,
            "interactiveConfig": [],
            "nestedFilter": {},
            "groupBy": [
              {
                "attribute": {
                  "id": attribute_helper.fetch_attribute_id('Date Range')['attributeId']
                }
              }
            ],
            "searchWidgetEnabled": false,
            "widgetSubscribes": []
          },
          {
            "existingId": 3,
            "title": "Tickets By  Source",
            "widgetType": "REPORT",
            "type": "CUSTOMIZED",
            "resourceId": resource_id_tkt,
            "chartType": "line",
            "measureUnit": "HOURS",
            "metrics": [
              {
                "id": 2312108,
                "source": {
                  "applicationId": application_id,
                  "tenantId": tenant_id
                },
                "applicationId": application_id,
                "function": "COUNT",
                "reportId": 3,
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
                "label": "Received tickets",
                "sortIndex": 1,
                "isHistoricOrTimeSpent": false,
                "nestedFilter": {
                  "filtersMap": {
                    "1": {
                      "attribute": {
                        "id": attribute_helper.fetch_attribute_id('Created Date')['attributeId']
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
                    "attribute": {
                      "id": attribute_helper.fetch_attribute_id('Date Range')['attributeId'],
                      "label": "Date Range",
                      "dataType": "Timestamp",
                      "fetchCustom": false,
                      "type": "DATEFILTER",
                      "isHistoricOrTimeSpent": false,
                      "isCustom": false,
                      "filterMandatory": false,
                      "searchEnabled": false,
                      "dependant": false,
                      "userDefined": false,
                      "enumerated": false,
                      "oneToManyCol": false
                    },
                    "label": "Date Range",
                    "index": 1,
                    "resourceId": resource_id_tkt,
                    "sortType": "asc",
                    "retain": false,
                    "splitrows": false,
                    "primary": false,
                    "paragraphField": false,
                    "groupByColumn": true,
                    "sortColumn": true,
                    "oneToManyCol": false,
                    "hyperLink": false,
                    "selected": false
                  },
                  {
                    "attribute": {
                      "id": attribute_helper.fetch_attribute_id('Source')['attributeId'],
                      "label": "Source",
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
                      "association": {
                        "resource": {
                          "id": 572,
                          "applicationId": application_id,
                          "physicalResource": {
                            "name": "ticket_source"
                          },
                          "custom": false
                        },
                        "name": "account_id_source_type_id"
                      },
                      "fetchCustom": false,
                      "type": "LOOKUP",
                      "isHistoricOrTimeSpent": false,
                      "isCustom": false,
                      "filterMandatory": false,
                      "searchEnabled": false,
                      "dependant": false,
                      "userDefined": false,
                      "enumerated": true,
                      "oneToManyCol": false
                    },
                    "label": "Source",
                    "index": 2,
                    "resourceId": resource_id_tkt,
                    "sortType": "asc",
                    "retain": false,
                    "splitrows": false,
                    "primary": false,
                    "paragraphField": false,
                    "groupByColumn": true,
                    "sortColumn": true,
                    "oneToManyCol": false,
                    "hyperLink": false,
                    "selected": false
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
                    "index": 3,
                    "resourceId": resource_id_tkt,
                    "retain": false,
                    "splitrows": false,
                    "primary": false,
                    "paragraphField": false,
                    "groupByColumn": false,
                    "sortColumn": false,
                    "oneToManyCol": false,
                    "hyperLink": false,
                    "selected": false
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
                    "index": 4,
                    "resourceId": resource_id_tkt,
                    "retain": false,
                    "splitrows": false,
                    "primary": false,
                    "paragraphField": false,
                    "groupByColumn": false,
                    "sortColumn": false,
                    "oneToManyCol": false,
                    "hyperLink": false,
                    "selected": false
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
                    "index": 5,
                    "resourceId": resource_id_tkt,
                    "retain": false,
                    "splitrows": false,
                    "primary": false,
                    "paragraphField": false,
                    "groupByColumn": false,
                    "sortColumn": false,
                    "oneToManyCol": false,
                    "hyperLink": false,
                    "selected": false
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
                    "index": 6,
                    "resourceId": resource_id_tkt,
                    "retain": false,
                    "splitrows": false,
                    "primary": false,
                    "paragraphField": false,
                    "groupByColumn": false,
                    "sortColumn": false,
                    "oneToManyCol": false,
                    "hyperLink": false,
                    "selected": false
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
                    "index": 7,
                    "resourceId": resource_id_tkt,
                    "retain": false,
                    "splitrows": false,
                    "primary": false,
                    "paragraphField": false,
                    "groupByColumn": false,
                    "sortColumn": false,
                    "oneToManyCol": false,
                    "hyperLink": false,
                    "selected": false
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
                  "id": attribute_helper.fetch_attribute_id('Date Range')['attributeId']
                }
              },
              {
                "attribute": {
                  "id": attribute_helper.fetch_attribute_id('Source')['attributeId']
                }
              }
            ],
            "searchWidgetEnabled": false,
            "widgetSubscribes": []
          }
        ],
        "name": "Tickets Report: Service Desk Load Analysis",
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
            "title": "Helpdesk Load Analysis",
            "layout": [
              {
                "i": "2",
                "x": 0,
                "y": 0,
                "w": 12,
                "h": 4
              },
              {
                "i": "3",
                "x": 0,
                "y": 4,
                "w": 12,
                "h": 4
              },
              {
                "i": "1",
                "x": 0,
                "y": 8,
                "w": 12,
                "h": 4
              }
            ],
            "reportIds": [
              {
                "id": 2,
                "sync": true
              },
              {
                "id": 3
              },
              {
                "id": 1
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
        },
        "reportSubscribes": []
      }
    end
  end
end
