# frozen_string_literal: true
class Export::DefaultReports::Templates::PerformanceAnalysis
  class << self
    def payload(user, attribute_helper, _report_type)
      base_payload(user, attribute_helper, 'Check how quickly and efficiently your agents resolve tickets')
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
            "title": "Response Accuracy",
            "widgetType": "REPORT",
            "type": "CUSTOMIZED",
            "styling": {
              "chart": {
                "colors": [
                  {
                    "type": "PALETTE",
                    "color": [
                      {
                        "key": "palette1",
                        "value": {
                          "colors": %w[#1479EB #85BEFF #EB8321 #F4B171 #00A35D #87D4B3 #A9A023 #DAD14D #0098A3 #5ECCD4 #BF1D47 #E27994 #586C7E #8D9FAF #A923A0 #D26ACC #795367 #B898A9 #4C6B6C #93B2B3]
                        },
                        "active": true
                      }
                    ]
                  }
                ],
                "elements": {
                  "text": "#636e72",
                  "lines": "#dadfe3"
                }
              }
            },
            "resourceId": resource_id_tkt,
            "chartType": "line",
            "metrics": [
              {
                "id": 2312196,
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
                "id": 2312197,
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
                "label": "Tickets with FCR",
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
                        "id": attribute_helper.fetch_attribute_id('First Contact Resolution Violated')['attributeId']
                      },
                      "operator": "IS",
                      "filterValue": {
                        "type": "SINGLE",
                        "value": "false"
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
                "id": 2312198,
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
                "label": "Tickets Resolved within SLA",
                "sortIndex": 3,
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
                        "id": attribute_helper.fetch_attribute_id('Resolution Status')['attributeId']
                      },
                      "operator": "IS",
                      "filterValue": {
                        "type": "SINGLE",
                        "value": "Within SLA"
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
                "id": 2527245,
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
                "label": "Tickets Reopened",
                "sortIndex": 4,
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
                        "id": attribute_helper.fetch_attribute_id('Reopen Count')['attributeId']
                      },
                      "operator": "GREATER_THAN",
                      "filterValue": {
                        "type": "SINGLE",
                        "value": "0"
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
            "existingId": 2,
            "title": "Response Time",
            "widgetType": "REPORT",
            "type": "CUSTOMIZED",
            "resourceId": resource_id_tkt,
            "chartType": "line",
            "measureUnit": "HOURS",
            "metrics": [
              {
                "id": 2312209,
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
                "label": "Average Response Time",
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
                "id": 2312210,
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
                "label": "Average First Response Time",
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
                }
              }
            ],
            "searchWidgetEnabled": false,
            "widgetSubscribes": []
          },
          {
            "existingId": 3,
            "title": "Tickets Assignment",
            "widgetType": "REPORT",
            "type": "CUSTOMIZED",
            "styling": {
              "header": {
                "color": "rgba(17, 19, 21, 1)"
              },
              "widget": {
                "border": "ALL",
                "bgColor": "rgba(255, 255, 255, 1)",
                "opacity": 100,
                "borderColor": "rgba(230, 232, 235, 1)",
                "borderStyle": "1",
                "borderRadius": "4",
                "borderWeight": "1"
              },
              "padding": {
                "top": "0",
                "left": "0",
                "right": "0",
                "bottom": "0"
              },
              "showHeader": true
            },
            "resourceId": resource_id_tkt,
            "chartType": "line",
            "metrics": [
              {
                "id": 2312199,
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
                "label": "Ticket Assignments",
                "sortIndex": 1,
                "isHistoricOrTimeSpent": false,
                "nestedFilter": {
                  "filtersMap": {
                    "1": {
                      "attribute": {
                        "id": attribute_helper.fetch_attribute_id('Assigned Date')['attributeId']
                      },
                      "operator": "DATE_RANGE_DIMENSION",
                      "global": false,
                      "restricted": false
                    },
                    "2": {
                      "attribute": {
                        "id": attribute_helper.fetch_attribute_id('agent_id')['attributeId']
                      },
                      "association": {
                        "1": {
                          "id": attribute_helper.fetch_attribute_id('agent_id')['association_id']
                        }
                      },
                      "operator": "IS_NOT_EMPTY",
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
                "id": 2312200,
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
                "label": "Number of Reassignments",
                "sortIndex": 2,
                "isHistoricOrTimeSpent": false,
                "nestedFilter": {
                  "filtersMap": {
                    "1": {
                      "attribute": {
                        "id": attribute_helper.fetch_attribute_id('Assigned Date')['attributeId']
                      },
                      "operator": "DATE_RANGE_DIMENSION",
                      "global": false,
                      "restricted": false
                    },
                    "2": {
                      "attribute": {
                        "id": attribute_helper.fetch_attribute_id('Agent Reassign Count')['attributeId']
                      },
                      "operator": "GREATER_THAN",
                      "filterValue": {
                        "type": "SINGLE",
                        "value": "0"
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
                  "id": attribute_helper.fetch_attribute_id('Date Range')['attributeId'],
                  "fetchCustom": false,
                  "isHistoricOrTimeSpent": false,
                  "isCustom": false,
                  "filterMandatory": false,
                  "searchEnabled": false,
                  "dependant": false,
                  "userDefined": false,
                  "enumerated": false,
                  "oneToManyCol": false
                }
              }
            ],
            "searchWidgetEnabled": false,
            "widgetSubscribes": []
          },
          {
            "existingId": 4,
            "title": "Average Customer Interactions vs Average Agent Interactions",
            "widgetType": "REPORT",
            "type": "CUSTOMIZED",
            "resourceId": resource_id_tkt,
            "chartType": "line",
            "metrics": [
              {
                "id": 2312211,
                "source": {
                  "applicationId": application_id,
                  "tenantId": tenant_id
                },
                "applicationId": application_id,
                "function": "AVG",
                "selectColumn": {
                  "id": attribute_helper.fetch_attribute_id('Customer Reply Count')['attributeId'],
                  "label": "Customer Reply Count",
                  "dataType": "Integer",
                  "attributeTypeValue": 15,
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
                "reportId": 4,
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
                "label": "Average Customer Interactions",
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
                "id": 2312212,
                "source": {
                  "applicationId": application_id,
                  "tenantId": tenant_id
                },
                "applicationId": application_id,
                "function": "AVG",
                "selectColumn": {
                  "id": attribute_helper.fetch_attribute_id('Agent Reply Count')['attributeId'],
                  "label": "Agent Reply Count",
                  "dataType": "Integer",
                  "attributeTypeValue": 15,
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
                "reportId": 4,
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
                "label": "Average Agent Interactions",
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
                }
              }
            ],
            "searchWidgetEnabled": false,
            "widgetSubscribes": []
          }
        ],
        "name": "Tickets Report: Service Desk Performance Analysis",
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
            "title": "Helpdesk Performance Analysis",
            "layout": [
              {
                "i": "1",
                "x": 0,
                "y": 0,
                "w": 12,
                "h": 3
              },
              {
                "i": "2",
                "x": 0,
                "y": 3,
                "w": 12,
                "h": 3
              },
              {
                "i": "4",
                "x": 0,
                "y": 6,
                "w": 12,
                "h": 3
              },
              {
                "i": "3",
                "x": 0,
                "y": 9,
                "w": 12,
                "h": 3
              }
            ],
            "reportIds": [
              {
                "id": 1
              },
              {
                "id": 2
              },
              {
                "id": 4
              },
              {
                "id": 3,
                "sync": true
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
