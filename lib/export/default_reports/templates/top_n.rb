# frozen_string_literal: true
class Export::DefaultReports::Templates::TopN
  class << self
    def payload(user, attribute_helper, report_type)
      @report_resource = nil
      case report_type&.to_sym
      when :agent
        @report_resource = 'agent_id'
        payload = base_payload(user, attribute_helper, 'View a list of your top performing agents or the ones that need improvement')
        transform_payload(payload, { name: 'Tickets Report: Agent Top-N Analysis', group_by: {
          "attribute": { "id": attribute_helper.fetch_attribute_id(@report_resource)['attributeId'] },
          "association": {
            "1": { "id": attribute_helper.fetch_attribute_id(@report_resource)['association_id'] }
          } }, excluded_widget_ids: [1, 6, 11], widget_layout_order: [4, 12, 7, 9, 8, 10, 3, 14, 5, 2, 13] }) # widget_layout_order contains widget ids
      when :group
        @report_resource = 'group_id'
        payload = base_payload(user, attribute_helper, 'View a list of your top performing groups or the ones that need improvement')
        transform_payload(payload, { name: 'Tickets Report: Group Top-N Analysis', group_by: {
          "attribute": { "id": attribute_helper.fetch_attribute_id(@report_resource)['attributeId'] },
          "association": {
            "1": { "id": attribute_helper.fetch_attribute_id(@report_resource)['association_id'] }
          } }, excluded_widget_ids: [1, 6, 11], widget_layout_order: [4, 12, 7, 9, 8, 10, 3, 14, 5, 2, 13] })
      when :department
        @report_resource = 'department_id'
        report_type = Account.current.msp_enabled? ? 'Customer' : 'Department'
        payload = base_payload(user, attribute_helper, 'View a list of your top performing departments or the ones that need improvement')
        transform_payload(payload, { name: "Tickets Report:  #{report_type} Top-N Analysis", group_by: {
          "attribute": { "id": attribute_helper.fetch_attribute_id(@report_resource)['attributeId'] },
          "association": {
            "1": { "id": attribute_helper.fetch_attribute_id(@report_resource)['association_id'] }
          } }, excluded_widget_ids: [3, 4, 9], widget_layout_order: [11, 12, 7, 8, 10, 14, 5, 2, 1, 13, 6] })
      else
        raise 'invalid report type'
      end
      payload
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
            "title": "Average Customer Interactions",
            "widgetType": "REPORT",
            "type": "CUSTOMIZED",
            "styling": {
              "chart": {
                "colors": [{}],
                "condition": [
                  {
                    "type": "METRIC",
                    "active": true,
                    "values": [
                      {
                        "label": "Total Tickets",
                        "metricId": 2568213,
                        "conditions": [
                          {
                            "color": "#1479EB",
                            "value": "0",
                            "operator": ""
                          }
                        ],
                        "metricIndex": 1,
                        "isPercentage": false,
                        "colorCategory": "DATA"
                      }
                    ],
                    "disable": false
                  },
                  {
                    "type": "GROUPBY",
                    "active": false,
                    "values": [
                      {
                        "label": "",
                        "dataType": "String",
                        "attribute": {
                          "id": attribute_helper.fetch_attribute_id(@report_resource)['attributeId'],
                          "dataType": "String"
                        },
                        "groupbyId": attribute_helper.fetch_attribute_id(@report_resource)['attributeId'],
                        "conditions": [
                          {
                            "color": "#1479EB",
                            "value": ""
                          }
                        ],
                        "association": {
                          "1": {
                            "id": attribute_helper.fetch_attribute_id(@report_resource)['association_id']
                          }
                        },
                        "groupbyIndex": 1,
                        "colorCategory": "DATA"
                      }
                    ],
                    "disable": false
                  }
                ]
              },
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
            "chartType": "horizontal_bar",
            "metrics": [
              {
                "id": 2568213,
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
                    "index": 1,
                    "resourceId": resource_id_tkt,
                    "retain": false,
                    "splitrows": false,
                    "primary": false,
                    "paragraphField": false,
                    "groupByColumn": false,
                    "sortColumn": true,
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
                  }
                ]
              }
            ],
            "sortLimit": 5,
            "sortType": "TOP",
            "interactiveConfig": [],
            "nestedFilter": {
              "filtersMap": {
                "1": {
                  "attribute": {
                    "id": attribute_helper.fetch_attribute_id(@report_resource)['attributeId']
                  },
                  "association": {
                    "1": {
                      "id": attribute_helper.fetch_attribute_id(@report_resource)['association_id']
                    }
                  },
                  "operator": "IS_NOT_EMPTY",
                  "global": false,
                  "restricted": false
                }
              },
              "equation": "(1)",
              "nestedFilterModule": "REPORT",
              "updatable": true,
              "empty": false
            },
            "groupBy": [],
            "searchWidgetEnabled": false,
            "widgetSubscribes": []
          },
          {
            "existingId": 2,
            "title": "Average Response time",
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
            "chartType": "horizontal_bar",
            "measureUnit": "HOURS",
            "metrics": [
              {
                "id": 2312228,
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
                        "id": attribute_helper.fetch_resource_id('helpdesk_user'),
                        "applicationId": application_id,
                        "label": "Users",
                        "physicalResource": {
                          "id": attribute_helper.fetch_resource_id('helpdesk_user'),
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
            "sortLimit": 5,
            "sortType": "TOP",
            "interactiveConfig": [],
            "nestedFilter": {
              "filtersMap": {
                "1": {
                  "attribute": {
                    "id": attribute_helper.fetch_attribute_id(@report_resource)['attributeId']
                  },
                  "association": {
                    "1": {
                      "id": attribute_helper.fetch_attribute_id(@report_resource)['association_id']
                    }
                  },
                  "operator": "IS_NOT_EMPTY",
                  "global": false,
                  "restricted": false
                }
              },
              "equation": "(1)",
              "nestedFilterModule": "REPORT",
              "updatable": true,
              "empty": false
            },
            "groupBy": [],
            "searchWidgetEnabled": false,
            "widgetSubscribes": []
          },
          {
            "existingId": 3,
            "title": "Average Agent Interactions",
            "widgetType": "REPORT",
            "type": "CUSTOMIZED",
            "resourceId": resource_id_tkt,
            "chartType": "horizontal_bar",
            "metrics": [
              {
                "id": 2312216,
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
                "label": "Average Agent Interactions",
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
                        "id": attribute_helper.fetch_resource_id('helpdesk_user'),
                        "applicationId": application_id,
                        "label": "Users",
                        "physicalResource": {
                          "id": attribute_helper.fetch_resource_id('helpdesk_user'),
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
            "sortLimit": 5,
            "sortType": "TOP",
            "interactiveConfig": [],
            "nestedFilter": {
              "filtersMap": {
                "1": {
                  "attribute": {
                    "id": attribute_helper.fetch_attribute_id(@report_resource)['attributeId']
                  },
                  "association": {
                    "1": {
                      "id": attribute_helper.fetch_attribute_id(@report_resource)['association_id']
                    }
                  },
                  "operator": "IS_NOT_EMPTY",
                  "global": false,
                  "restricted": false
                }
              },
              "equation": "(1)",
              "nestedFilterModule": "REPORT",
              "updatable": true,
              "empty": false
            },
            "groupBy": [],
            "searchWidgetEnabled": false,
            "widgetSubscribes": []
          },
          {
            "existingId": 4,
            "title": "Tickets Assigned",
            "widgetType": "REPORT",
            "type": "CUSTOMIZED",
            "resourceId": resource_id_tkt,
            "chartType": "horizontal_bar",
            "metrics": [
              {
                "id": 2312217,
                "source": {
                  "applicationId": application_id,
                  "tenantId": tenant_id
                },
                "applicationId": application_id,
                "function": "COUNT",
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
                "label": "No.of Tickets",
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
                    }
                  },
                  "equation": "(1)",
                  "nestedFilterModule": "METRIC",
                  "updatable": true,
                  "empty": false
                },
                "configs": []
              }
            ],
            "sortLimit": 5,
            "sortType": "TOP",
            "interactiveConfig": [],
            "nestedFilter": {
              "filtersMap": {
                "1": {
                  "attribute": {
                    "id": attribute_helper.fetch_attribute_id(@report_resource)['attributeId']
                  },
                  "association": {
                    "1": {
                      "id": attribute_helper.fetch_attribute_id(@report_resource)['association_id']
                    }
                  },
                  "operator": "IS_NOT_EMPTY",
                  "global": false,
                  "restricted": false
                }
              },
              "equation": "(1)",
              "nestedFilterModule": "REPORT",
              "updatable": true,
              "empty": false
            },
            "groupBy": [],
            "searchWidgetEnabled": false,
            "widgetSubscribes": []
          },
          {
            "existingId": 5,
            "title": "Average First Response time",
            "widgetType": "REPORT",
            "type": "CUSTOMIZED",
            "resourceId": resource_id_tkt,
            "chartType": "horizontal_bar",
            "measureUnit": "HOURS",
            "metrics": [
              {
                "id": 2312226,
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
                "reportId": 5,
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
                        "id": attribute_helper.fetch_resource_id('helpdesk_user'),
                        "applicationId": application_id,
                        "label": "Users",
                        "physicalResource": {
                          "id": attribute_helper.fetch_resource_id('helpdesk_user'),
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
            "sortLimit": 5,
            "sortType": "TOP",
            "interactiveConfig": [],
            "nestedFilter": {
              "filtersMap": {
                "1": {
                  "attribute": {
                    "id": attribute_helper.fetch_attribute_id(@report_resource)['attributeId']
                  },
                  "association": {
                    "1": {
                      "id": attribute_helper.fetch_attribute_id(@report_resource)['association_id']
                    }
                  },
                  "operator": "IS_NOT_EMPTY",
                  "global": false,
                  "restricted": false
                }
              },
              "equation": "(1)",
              "nestedFilterModule": "REPORT",
              "updatable": true,
              "empty": false
            },
            "groupBy": [],
            "searchWidgetEnabled": false,
            "widgetSubscribes": []
          },
          {
            "existingId": 6,
            "title": "Frustrated Customers",
            "widgetType": "REPORT",
            "type": "CUSTOMIZED",
            "styling": {
              "chart": {
                "colors": [
                  {},

                ],
                "condition": [
                  {
                    "type": "METRIC",
                    "active": true,
                    "values": [
                      {
                        "label": "Percentage Tickets",
                        "conditions": [
                          {
                            "color": "#1479EB",
                            "value": "0",
                            "operator": ""
                          }
                        ],
                        "metricIndex": 1,
                        "isPercentage": true,
                        "colorCategory": "DATA"
                      }
                    ],
                    "disable": false
                  },
                  {
                    "type": "GROUPBY",
                    "active": false,
                    "values": [
                      {
                        "label": "",
                        "dataType": "String",
                        "attribute": {
                          "id": attribute_helper.fetch_attribute_id(@report_resource)['attributeId'],
                          "dataType": "String"
                        },
                        "groupbyId": attribute_helper.fetch_attribute_id(@report_resource)['attributeId'],
                        "conditions": [
                          {
                            "color": "#1479EB",
                            "value": ""
                          }
                        ],
                        "association": {
                          "1": {
                            "id": attribute_helper.fetch_attribute_id('department_id')['association_id']
                          }
                        },
                        "groupbyIndex": 1,
                        "colorCategory": "DATA"
                      }
                    ],
                    "disable": false
                  }
                ]
              },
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
            "chartType": "horizontal_bar",
            "metrics": [
              {
                "id": 2568218,
                "source": {
                  "applicationId": application_id,
                  "tenantId": tenant_id
                },
                "applicationId": application_id,
                "function": "PERCENTAGE",
                "reportId": 6,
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
                "label": "Percentage Tickets",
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
                "configs": []
              }
            ],
            "sortLimit": 5,
            "sortType": "TOP",
            "interactiveConfig": [],
            "nestedFilter": {
              "filtersMap": {
                "1": {
                  "attribute": {
                    "id": attribute_helper.fetch_attribute_id(@report_resource)['attributeId']
                  },
                  "association": {
                    "1": {
                      "id": attribute_helper.fetch_attribute_id(@report_resource)['association_id']
                    }
                  },
                  "operator": "IS_NOT_EMPTY",
                  "global": false,
                  "restricted": false
                },
                "2": {
                  "attribute": {
                    "id": attribute_helper.fetch_attribute_id('survey_name')['attributeId']
                  },
                  "association": {
                    "1": {
                      "id": attribute_helper.fetch_attribute_id('survey_name')['association_id']
                    }
                  },
                  "operator": "IS_NOT_EMPTY",
                  "global": false,
                  "restricted": false
                },
                "3": {
                  "attribute": {
                    "id": attribute_helper.fetch_attribute_id('survey_result')['attributeId']
                  },
                  "association": {
                    "1": {
                      "id": attribute_helper.fetch_attribute_id('survey_result')['association_id']
                    }
                  },
                  "operator": "IS",
                  "filterValue": {
                    "type": "SINGLE",
                    "value": "unhappy"
                  },
                  "global": false,
                  "restricted": false
                }
              },
              "equation": "(1A2A3)",
              "nestedFilterModule": "REPORT",
              "updatable": true,
              "empty": false
            },
            "groupBy": [],
            "searchWidgetEnabled": false,
            "widgetSubscribes": []
          },
          {
            "existingId": 7,
            "title": "Tickets Backlog",
            "widgetType": "REPORT",
            "type": "CUSTOMIZED",
            "resourceId": resource_id_tkt,
            "chartType": "horizontal_bar",
            "metrics": [
              {
                "id": 2312239,
                "source": {
                  "applicationId": application_id,
                  "tenantId": tenant_id
                },
                "applicationId": application_id,
                "function": "COUNT",
                "reportId": 7,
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
                "sortIndex": 1,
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
                        "id": attribute_helper.fetch_resource_id('helpdesk_user'),
                        "applicationId": application_id,
                        "label": "Users",
                        "physicalResource": {
                          "id": attribute_helper.fetch_resource_id('helpdesk_user'),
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
            "sortLimit": 5,
            "sortType": "TOP",
            "interactiveConfig": [],
            "nestedFilter": {
              "filtersMap": {
                "1": {
                  "attribute": {
                    "id": attribute_helper.fetch_attribute_id(@report_resource)['attributeId']
                  },
                  "association": {
                    "1": {
                      "id": attribute_helper.fetch_attribute_id(@report_resource)['association_id']
                    }
                  },
                  "operator": "IS_NOT_EMPTY",
                  "global": false,
                  "restricted": false
                }
              },
              "equation": "(1)",
              "nestedFilterModule": "REPORT",
              "updatable": true,
              "empty": false
            },
            "groupBy": [],
            "searchWidgetEnabled": false,
            "widgetSubscribes": []
          },
          {
            "existingId": 8,
            "title": "FCR %",
            "widgetType": "REPORT",
            "type": "CUSTOMIZED",
            "styling": {
              "chart": {
                "elements": nil
              },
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
            "chartType": "horizontal_bar",
            "metrics": [
              {
                "id": 2312222,
                "source": {
                  "applicationId": application_id,
                  "tenantId": tenant_id
                },
                "applicationId": application_id,
                "function": "PERCENTAGE",
                "reportId": 8,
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
                "label": "FCR%",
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
                        "id": attribute_helper.fetch_resource_id('helpdesk_user'),
                        "applicationId": application_id,
                        "label": "Users",
                        "physicalResource": {
                          "id": attribute_helper.fetch_resource_id('helpdesk_user'),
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
            "sortLimit": 5,
            "sortType": "TOP",
            "interactiveConfig": [],
            "nestedFilter": {
              "filtersMap": {
                "1": {
                  "attribute": {
                    "id": attribute_helper.fetch_attribute_id(@report_resource)['attributeId']
                  },
                  "association": {
                    "1": {
                      "id": attribute_helper.fetch_attribute_id(@report_resource)['association_id']
                    }
                  },
                  "operator": "IS_NOT_EMPTY",
                  "global": false,
                  "restricted": false
                }
              },
              "equation": "(1)",
              "nestedFilterModule": "REPORT",
              "updatable": true,
              "empty": false
            },
            "groupBy": [],
            "searchWidgetEnabled": false,
            "widgetSubscribes": []
          },
          {
            "existingId": 9,
            "title": "Num. of Reopens",
            "widgetType": "REPORT",
            "type": "CUSTOMIZED",
            "resourceId": resource_id_tkt,
            "chartType": "horizontal_bar",
            "metrics": [
              {
                "id": 2312245,
                "source": {
                  "applicationId": application_id,
                  "tenantId": tenant_id
                },
                "applicationId": application_id,
                "function": "SUM",
                "selectColumn": {
                  "id": attribute_helper.fetch_attribute_id('Reopen Count')['attributeId'],
                  "label": "Reopen Count",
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
                "reportId": 9,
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
                "label": "Number of Reopens",
                "sortIndex": 1,
                "isHistoricOrTimeSpent": false,
                "nestedFilter": {
                  "filtersMap": {
                    "1": {
                      "attribute": {
                        "id": attribute_helper.fetch_attribute_id('Last Updated Date')['attributeId']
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
                        "id": attribute_helper.fetch_resource_id('helpdesk_user'),
                        "applicationId": application_id,
                        "label": "Users",
                        "physicalResource": {
                          "id": attribute_helper.fetch_resource_id('helpdesk_user'),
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
            "sortLimit": 5,
            "sortType": "TOP",
            "interactiveConfig": [],
            "nestedFilter": {
              "filtersMap": {
                "1": {
                  "attribute": {
                    "id": attribute_helper.fetch_attribute_id(@report_resource)['attributeId']
                  },
                  "association": {
                    "1": {
                      "id": attribute_helper.fetch_attribute_id(@report_resource)['association_id']
                    }
                  },
                  "operator": "IS_NOT_EMPTY",
                  "global": false,
                  "restricted": false
                }
              },
              "equation": "(1)",
              "nestedFilterModule": "REPORT",
              "updatable": true,
              "empty": false
            },
            "groupBy": [],
            "searchWidgetEnabled": false,
            "widgetSubscribes": []
          },
          {
            "existingId": 10,
            "title": (!'department_id'.eql?(@report_resource)) ? "SLA %" : "SLA Violations %",
            "widgetType": "REPORT",
            "type": "CUSTOMIZED",
            "resourceId": resource_id_tkt,
            "chartType": "horizontal_bar",
            "metrics": [
              {
                "id": 2312232,
                "source": {
                  "applicationId": application_id,
                  "tenantId": tenant_id
                },
                "applicationId": application_id,
                "function": "PERCENTAGE",
                "reportId": 10,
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
                "label": (!'department_id'.eql?(@report_resource)) ? "SLA%" : "SLA Violations%",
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
                        "id": attribute_helper.fetch_attribute_id('Resolution Status')['attributeId']
                      },
                      "operator": "IS",
                      "filterValue": {
                        "type": "SINGLE",
                        "value": (!'department_id'.eql?(@report_resource)) ? "Within SLA" : "SLA Violated",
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
                        "id": attribute_helper.fetch_resource_id('helpdesk_user'),
                        "applicationId": application_id,
                        "label": "Users",
                        "physicalResource": {
                          "id": attribute_helper.fetch_resource_id('helpdesk_user'),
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
            "sortLimit": 5,
            "sortType": "TOP",
            "interactiveConfig": [],
            "nestedFilter": {
              "filtersMap": {
                "1": {
                  "attribute": {
                    "id": attribute_helper.fetch_attribute_id(@report_resource)['attributeId']
                  },
                  "association": {
                    "1": {
                      "id": attribute_helper.fetch_attribute_id(@report_resource)['association_id']
                    }
                  },
                  "operator": "IS_NOT_EMPTY",
                  "global": false,
                  "restricted": false
                }
              },
              "equation": "(1)",
              "nestedFilterModule": "REPORT",
              "updatable": true,
              "empty": false
            },
            "groupBy": [],
            "searchWidgetEnabled": false,
            "widgetSubscribes": []
          },
          {
            "existingId": 11,
            "title": "Tickets Submitted",
            "widgetType": "REPORT",
            "type": "CUSTOMIZED",
            "resourceId": resource_id_tkt,
            "chartType": "horizontal_bar",
            "metrics": [
              {
                "id": 2566770,
                "source": {
                  "applicationId": application_id,
                  "tenantId": tenant_id
                },
                "applicationId": application_id,
                "function": "COUNT",
                "reportId": 11,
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
                "label": "Submitted Tickets",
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
                    }
                  },
                  "equation": "(1)",
                  "nestedFilterModule": "METRIC",
                  "updatable": true,
                  "empty": false
                },
                "configs": []
              }
            ],
            "sortLimit": 5,
            "sortType": "TOP",
            "interactiveConfig": [],
            "nestedFilter": {
              "filtersMap": {
                "1": {
                  "attribute": {
                    "id": attribute_helper.fetch_attribute_id(@report_resource)['attributeId']
                  },
                  "association": {
                    "1": {
                      "id": attribute_helper.fetch_attribute_id(@report_resource)['association_id']
                    }
                  },
                  "operator": "IS_NOT_EMPTY",
                  "global": false,
                  "restricted": false
                }
              },
              "equation": "(1)",
              "nestedFilterModule": "REPORT",
              "updatable": true,
              "empty": false
            },
            "groupBy": [],
            "searchWidgetEnabled": false,
            "widgetSubscribes": []
          },
          {
            "existingId": 12,
            "title": "Tickets Resolved",
            "widgetType": "REPORT",
            "type": "CUSTOMIZED",
            "resourceId": resource_id_tkt,
            "chartType": "horizontal_bar",
            "metrics": [
              {
                "id": 2312231,
                "source": {
                  "applicationId": application_id,
                  "tenantId": tenant_id
                },
                "applicationId": application_id,
                "function": "COUNT",
                "reportId": 12,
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
                "label": "No.of Tickets",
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
                        "id": attribute_helper.fetch_resource_id('helpdesk_user'),
                        "applicationId": application_id,
                        "label": "Users",
                        "physicalResource": {
                          "id": attribute_helper.fetch_resource_id('helpdesk_user'),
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
            "sortLimit": 5,
            "sortType": "TOP",
            "interactiveConfig": [],
            "nestedFilter": {
              "filtersMap": {
                "1": {
                  "attribute": {
                    "id": attribute_helper.fetch_attribute_id(@report_resource)['attributeId']
                  },
                  "association": {
                    "1": {
                      "id": attribute_helper.fetch_attribute_id(@report_resource)['association_id']
                    }
                  },
                  "operator": "IS_NOT_EMPTY",
                  "global": false,
                  "restricted": false
                }
              },
              "equation": "(1)",
              "nestedFilterModule": "REPORT",
              "updatable": true,
              "empty": false
            },
            "groupBy": [],
            "searchWidgetEnabled": false,
            "widgetSubscribes": []
          },
          {
            "existingId": 13,
            "title": "Happy Customers",
            "widgetType": "REPORT",
            "type": "CUSTOMIZED",
            "styling": {
              "chart": {
                "condition": [
                  {
                    "type": "METRIC",
                    "active": true,
                    "values": [
                      {
                        "label": "Total Tickets",
                        "metricId": 2568121,
                        "conditions": [
                          {
                            "color": "#1479EB",
                            "value": "0",
                            "operator": ""
                          }
                        ],
                        "metricIndex": 1,
                        "isPercentage": true,
                        "colorCategory": "DATA",
                        "performanceMetric": false
                      }
                    ]
                  },
                  {
                    "type": "GROUPBY",
                    "active": false,
                    "values": [
                      {
                        "type": "DIRECT",
                        "label": "Department Name",
                        "dataType": "String",
                        "attribute": {
                          "id": attribute_helper.fetch_attribute_id('department_id')['attributeId'],
                          "type": "DIRECT",
                          "label": "Name",
                          "dataType": "String",
                          "isCustom": false,
                          "resource": {
                            "id": attribute_helper.fetch_resource_id('helpdesk_department'),
                            "label": "Department",
                            "custom": false,
                            "applicationId": application_id,
                            "physicalResource": {
                              "id": attribute_helper.fetch_resource_id('helpdesk_department'),
                              "name": "helpdesk_department"
                            }
                          },
                          "dependant": false,
                          "enumerated": false,
                          "fetchCustom": false,
                          "userDefined": false,
                          "oneToManyCol": false,
                          "searchEnabled": true,
                          "filterMandatory": false,
                          "isHistoricOrTimeSpent": false
                        },
                        "groupbyId": attribute_helper.fetch_attribute_id('department_id')['attributeId'],
                        "conditions": [
                          {
                            "color": "#1479EB",
                            "value": ""
                          }
                        ],
                        "association": {
                          "1": {
                            "id": attribute_helper.fetch_attribute_id('department_id')['association_id'],
                            "name": "account_id_department_id",
                            "label": "Department",
                            "resource": {
                              "id": attribute_helper.fetch_resource_id('helpdesk_department'),
                              "label": "Department",
                              "custom": false,
                              "applicationId": application_id,
                              "physicalResource": {
                                "id": attribute_helper.fetch_resource_id('helpdesk_department'),
                                "name": "helpdesk_department"
                              }
                            }
                          }
                        },
                        "groupbyIndex": 1,
                        "colorCategory": "DATA"
                      }
                    ]
                  }
                ]
              },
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
            "chartType": "horizontal_bar",
            "metrics": [
              {
                "id": 2568121,
                "source": {
                  "applicationId": application_id,
                  "tenantId": tenant_id
                },
                "applicationId": application_id,
                "function": "PERCENTAGE",
                "reportId": 13,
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
                "label": "Percentage Tickets",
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
                    "index": 1,
                    "resourceId": resource_id_tkt,
                    "retain": false,
                    "splitrows": false,
                    "primary": false,
                    "paragraphField": false,
                    "groupByColumn": false,
                    "sortColumn": true,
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
                  }
                ]
              }
            ],
            "sortLimit": 5,
            "sortType": "TOP",
            "interactiveConfig": [],
            "nestedFilter": {
              "filtersMap": {
                "1": {
                  "attribute": {
                    "id": attribute_helper.fetch_attribute_id(@report_resource)['attributeId']
                  },
                  "association": {
                    "1": {
                      "id": attribute_helper.fetch_attribute_id(@report_resource)['association_id']
                    }
                  },
                  "operator": "IS_NOT_EMPTY",
                  "global": false,
                  "restricted": false
                },
                "2": {
                  "attribute": {
                    "id": attribute_helper.fetch_attribute_id('survey_name')['attributeId']
                  },
                  "association": {
                    "1": {
                      "id": attribute_helper.fetch_attribute_id('survey_name')['association_id']
                    }
                  },
                  "operator": "IS_NOT_EMPTY",
                  "global": false,
                  "restricted": false
                },
                "3": {
                  "attribute": {
                    "id": attribute_helper.fetch_attribute_id('survey_result')['attributeId']
                  },
                  "association": {
                    "1": {
                      "id": attribute_helper.fetch_attribute_id('survey_result')['association_id']
                    }
                  },
                  "operator": "IS",
                  "filterValue": {
                    "type": "SINGLE",
                    "value": "happy"
                  },
                  "global": false,
                  "restricted": false
                }
              },
              "equation": "(1A2A3)",
              "nestedFilterModule": "REPORT",
              "updatable": true,
              "empty": false
            },
            "groupBy": [],
            "searchWidgetEnabled": false,
            "widgetSubscribes": []
          },
          {
            "existingId": 14,
            "title": "Average Resolution time",
            "widgetType": "REPORT",
            "type": "CUSTOMIZED",
            "resourceId": resource_id_tkt,
            "chartType": "horizontal_bar",
            "measureUnit": "HOURS",
            "metrics": [
              {
                "id": 2312244,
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
                "reportId": 14,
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
                "label": "Average Resolution time",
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
                        "id": attribute_helper.fetch_resource_id('helpdesk_user'),
                        "applicationId": application_id,
                        "label": "Users",
                        "physicalResource": {
                          "id": attribute_helper.fetch_resource_id('helpdesk_user'),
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
            "sortLimit": 5,
            "sortType": "TOP",
            "interactiveConfig": [],
            "nestedFilter": {
              "filtersMap": {
                "1": {
                  "attribute": {
                    "id": attribute_helper.fetch_attribute_id(@report_resource)['attributeId']
                  },
                  "association": {
                    "1": {
                      "id": attribute_helper.fetch_attribute_id(@report_resource)['association_id']
                    }
                  },
                  "operator": "IS_NOT_EMPTY",
                  "global": false,
                  "restricted": false
                }
              },
              "equation": "(1)",
              "nestedFilterModule": "REPORT",
              "updatable": true,
              "empty": false
            },
            "groupBy": [],
            "searchWidgetEnabled": false,
            "widgetSubscribes": []
          }
        ],
        "name": "Migration Comparison and Top N",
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
            "title": "Page 1",
            "layout": [
              {
                "i": "4",
                "x": 0,
                "y": 0,
                "w": 3,
                "h": 3
              },
              {
                "i": "12",
                "x": 4,
                "y": 0,
                "w": 3,
                "h": 3
              },
              {
                "i": "7",
                "x": 8,
                "y": 0,
                "w": 3,
                "h": 3
              },
              {
                "i": "9",
                "x": 0,
                "y": 4,
                "w": 3,
                "h": 3
              },
              {
                "i": "8",
                "x": 4,
                "y": 4,
                "w": 3,
                "h": 3
              },
              {
                "i": "10",
                "x": 8,
                "y": 4,
                "w": 3,
                "h": 3
              },
              {
                "i": "3",
                "x": 0,
                "y": 8,
                "w": 3,
                "h": 3
              },
              {
                "i": "2",
                "x": 3,
                "y": 8,
                "w": 3,
                "h": 3
              },
              {
                "i": "5",
                "x": 6,
                "y": 8,
                "w": 3,
                "h": 3
              },
              {
                "i": "14",
                "x": 9,
                "y": 8,
                "w": 3,
                "h": 3
              },
              {
                "i": "11",
                "x": 0,
                "y": 0,
                "w": 3,
                "h": 3
              },
              {
                "i": "13",
                "x": 4,
                "y": 0,
                "w": 3,
                "h": 3
              },
              {
                "i": "6",
                "x": 8,
                "y": 0,
                "w": 3,
                "h": 3
              },
              {
                "i": "1",
                "x": 0,
                "y": 4,
                "w": 3,
                "h": 3
              }
            ],
            "reportIds": [
              {
                "id": 4
              },
              {
                "id": 12
              },
              {
                "id": 7
              },
              {
                "id": 9
              },
              {
                "id": 8
              },
              {
                "id": 10
              },
              {
                "id": 3
              },
              {
                "id": 14
              },
              {
                "id": 5
              },
              {
                "id": 2
              },
              {
                "id": 11
              },
              {
                "id": 13
              },
              {
                "id": 6
              },
              {
                "id": 1
              }
            ],
            "layoutMode": {
              "mode": "Landscape",
              "aspectRatio": {
                "width": 9,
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

    def transform_payload(payload, params = {})
      return if params.blank?
      payload[:name] = params[:name]

      payload[:widgets].reject! { |widget| params[:excluded_widget_ids].include?(widget[:existingId]) }

      payload[:widgets].each do |widget|
        widget[:groupBy] << params[:group_by]
      end

      # remove the layout and modify the coordinates
      payload[:layout].each do |page|
        page[:layout] = page[:layout].reject { |l| params[:excluded_widget_ids].include?(l[:i].to_i) }
        page[:layout].each_with_index { |l, i| l[:i] = params[:widget_layout_order][i].to_s }
        page[:reportIds] = params[:widget_layout_order].map { |id| { id: id } }
        configure_layout(page[:layout]) # reconfigure the layout
      end
    end

    # Need to begin from first widget and adjust next widgets relatively
    def configure_layout(page_layout)
      x_axis = 0
      y_axis = 0
      max_widgets_in_a_row = 4
      height = 3
      width = 3
      page_layout.each do |layout|
        layout[:x] = x_axis
        layout[:y] = y_axis
        layout[:h] = height
        layout[:w] = width
        max_allowed_space_in_a_row = width * max_widgets_in_a_row
        x_axis = (x_axis + width) % max_allowed_space_in_a_row
        y_axis += height if x_axis == 0
      end
    end
  end
end
