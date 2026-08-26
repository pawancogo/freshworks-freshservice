# frozen_string_literal: true
class Export::DefaultReports::Templates::HelpdeskAtAGlance
  class << self
    def payload(user, attribute_helper, report_type)
      case report_type&.to_sym
      when :glance
        return base_payload(user, attribute_helper, 'Get a quick overview of all the tickets that came in during the selected date range')
      when :agent_glance
        payload = base_payload(user, attribute_helper, 'Analyse the performance of a specific agent during the selected date range')
        transform_payload(payload, { name: 'Tickets Report: Agent At A Glance',
                                     filters_map: { "1": {
                                       "attribute": { "id": attribute_helper.fetch_attribute_id('agent_id')['attributeId'] },
                                       "association": { "1": { "id": attribute_helper.fetch_attribute_id('agent_id')['association_id'] } },
                                       "operator": "IS_ANY" }, "2": {
                                       "attribute": { "id": attribute_helper.fetch_attribute_id('Date Range')['attributeId'] },
                                       "operator": "IN_THE_LAST",
                                       "filterValue": { "type": "TIMEDURATION", "value": 30, "unit": "DAYS" }, "global": false, "restricted": false } },
                                     equation: '((1)A(2))' })
      when :group_glance
        payload = base_payload(user, attribute_helper, 'Analyse the performance of a specific group during the selected date range')
        transform_payload(payload, { name: 'Tickets Report: Group At A Glance',
                                     filters_map: { "1": {
                                       "attribute": { "id": attribute_helper.fetch_attribute_id('group_id')['attributeId'] },
                                       "association": { "1": { "id": attribute_helper.fetch_attribute_id('group_id')['association_id'] } },
                                       "operator": "IS_ANY" }, "2": {
                                       "attribute": { "id": attribute_helper.fetch_attribute_id('Date Range')['attributeId'] },
                                       "operator": "IN_THE_LAST",
                                       "filterValue": { "type": "TIMEDURATION", "value": 30, "unit": "DAYS" }, "global": false, "restricted": false } },
                                     equation: '((1)A(2))' })
      when :department_glance
        report_type = Account.current.msp_enabled? ? 'Customer' : 'Department'
        payload = base_payload(user, attribute_helper, 'Analyse the performance of a specific department during the selected date range')
        transform_payload(payload, { name: "Tickets Report: #{report_type} At A Glance",
                                     filters_map: { "1": {
                                       "attribute": { "id": attribute_helper.fetch_attribute_id('department_id')['attributeId'] },
                                       "association": { "1": { "id": attribute_helper.fetch_attribute_id('department_id')['association_id'] } },
                                       "operator": "IS_ANY" }, "2": {
                                       "attribute": { "id": attribute_helper.fetch_attribute_id('Date Range')['attributeId'] },
                                       "operator": "IN_THE_LAST",
                                       "filterValue": { "type": "TIMEDURATION", "value": 30, "unit": "DAYS" }, "global": false, "restricted": false } },
                                     equation: '((1)A(2))' })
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
            "title": "Tickets By Priority",
            "widgetType": "REPORT",
            "type": "CUSTOMIZED",
            "styling": {
              "chart": {
                "colors": [
                  {
                    "type": "SEQUENTIAL",
                    "color": [
                      {
                        "key": "sequential1",
                        "value": {
                          "colors": %w[#061F26 #0a343f #0e4859 #125d72 #16728b #1a86a5 #1e9bbe #22b0d7 #26c4f1 #2ad9ff]
                        },
                        "active": true
                      },
                      {
                        "key": "sequential2",
                        "value": {
                          "colors": %w[#141F07 #21340c #2f4810 #3c5d15 #49721a #57861e #649b23 #71b028 #7fc42c #8cd931]
                        },
                        "active": false
                      },
                      {
                        "key": "sequential3",
                        "value": {
                          "colors": %w[#30140F #502119 #702f23 #903c2d #b04937 #d05741 #f0644b #ff7155 #ff7f5f #ff8c69]
                        },
                        "active": false
                      },
                      {
                        "key": "sequential4",
                        "value": {
                          "color": "rgba(98, 169, 189, 1)",
                          "colors": [
                            "rgba(98, 169, 189, 1)",
                            "#a3ffff",
                            "#e5ffff",
                            "#ffffff",
                            "#ffffff",
                            "#ffffff",
                            "#ffffff",
                            "#ffffff",
                            "#ffffff",
                            "#ffffff"
                          ],
                          "custom": true
                        },
                        "active": false
                      }
                    ]
                  }
                ],
                "custom": true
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
              "bgColor": "rgba(255, 255, 255, 1)",
              "padding": {
                "top": "0",
                "left": "0",
                "right": "0",
                "bottom": "0"
              },
              "showHeader": true
            },
            "resourceId": resource_id_tkt,
            "chartType": "donut",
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
                "label": "Total Tickets",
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
                      "id": attribute_helper.fetch_attribute_id('Priority')['attributeId'],
                      "label": "Priority",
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
                    "label": "Priority",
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
                    "sortColumn": false,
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
              }
            ],
            "sortLimit": 0,
            "interactiveConfig": [],
            "nestedFilter": {},
            "groupBy": [
              {
                "attribute": {
                  "id": attribute_helper.fetch_attribute_id('Priority')['attributeId']
                }
              }
            ],
            "searchWidgetEnabled": false,
            "widgetSubscribes": []
          },
          {
            "existingId": 2,
            "title": "Resolved tickets",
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
              "bgColor": "rgba(255, 255, 255, 1)",
              "padding": {
                "top": "0",
                "left": "0",
                "right": "0",
                "bottom": "0"
              },
              "showHeader": false
            },
            "resourceId": resource_id_tkt,
            "chartType": "text",
            "metrics": [
              {
                "source": {
                  "applicationId": application_id,
                  "tenantId": tenant_id
                },
                "applicationId": application_id,
                "function": "COUNT",
                "selectColumn": {
                  "id": attribute_helper.fetch_attribute_id('Resolved Tickets')['attributeId'],
                  "label": "Resolved Tickets",
                  "dataType": "Integer",
                  "attributeTypeValue": 8,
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
                  "type": "DERIVED",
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
                "label": "Resolved Tickets",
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
                    "sortColumn": false,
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
                    "selected": false,
                    "hyperLink": false,
                    "oneToManyCol": false
                  }
                ]
              }
            ],
            "sortLimit": 0,
            "interactiveConfig": [],
            "nestedFilter": {},
            "groupBy": [],
            "searchWidgetEnabled": false,
            "widgetSubscribes": []
          },
          {
            "existingId": 3,
            "title": "Average Customer Interactions",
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
              "showHeader": false
            },
            "resourceId": resource_id_tkt,
            "chartType": "text",
            "measureUnit": "HOURS",
            "metrics": [
              {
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
                "configs": []
              }
            ],
            "sortLimit": 0,
            "interactiveConfig": [],
            "nestedFilter": {},
            "groupBy": [],
            "searchWidgetEnabled": false,
            "widgetSubscribes": []
          },
          {
            "existingId": 4,
            "title": "Backlog tickets",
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
              "bgColor": "rgba(255, 255, 255, 1)",
              "padding": {
                "top": "0",
                "left": "0",
                "right": "0",
                "bottom": "0"
              },
              "showHeader": false
            },
            "resourceId": resource_id_tkt,
            "chartType": "text",
            "metrics": [
              {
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
                    "sortColumn": false,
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
                    "selected": false,
                    "hyperLink": false,
                    "oneToManyCol": false
                  }
                ]
              }
            ],
            "sortLimit": 0,
            "interactiveConfig": [],
            "nestedFilter": {},
            "groupBy": [],
            "searchWidgetEnabled": false,
            "widgetSubscribes": []
          },
          {
            "existingId": 5,
            "title": "SLA %",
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
              "showHeader": false
            },
            "resourceId": resource_id_tkt,
            "chartType": "text",
            "metrics": [
              {
                "source": {
                  "applicationId": application_id,
                  "tenantId": tenant_id
                },
                "applicationId": application_id,
                "function": "PERCENTAGE",
                "selectColumn": {
                  "id": attribute_helper.fetch_attribute_id('Tickets within Resolution SLA')['attributeId'],
                  "label": "Tickets within Resolution SLA",
                  "dataType": "Integer",
                  "attributeTypeValue": 8,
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
                  "type": "DERIVED",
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
                "label": "SLA %",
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
                    "sortColumn": false,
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
                    "selected": false,
                    "hyperLink": false,
                    "oneToManyCol": false
                  }
                ]
              }
            ],
            "sortLimit": 0,
            "interactiveConfig": [],
            "nestedFilter": {},
            "groupBy": [],
            "searchWidgetEnabled": false,
            "widgetSubscribes": []
          },
          {
            "existingId": 6,
            "title": "Number of Reassigns",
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
              "showHeader": false
            },
            "resourceId": resource_id_tkt,
            "chartType": "text",
            "metrics": [
              {
                "source": {
                  "applicationId": application_id,
                  "tenantId": tenant_id
                },
                "applicationId": application_id,
                "function": "SUM",
                "selectColumn": {
                  "id": attribute_helper.fetch_attribute_id('Agent Reassign Count')['attributeId'],
                  "label": "Agent Reassign Count",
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
                "label": "Number of Reassigns",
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
                    "sortColumn": false,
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
                    "selected": false,
                    "hyperLink": false,
                    "oneToManyCol": false
                  }
                ]
              }
            ],
            "sortLimit": 0,
            "interactiveConfig": [],
            "nestedFilter": {},
            "groupBy": [],
            "searchWidgetEnabled": false,
            "widgetSubscribes": []
          },
          {
            "existingId": 7,
            "title": "Average Agent Interactions",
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
              "showHeader": false
            },
            "resourceId": resource_id_tkt,
            "chartType": "text",
            "measureUnit": "HOURS",
            "metrics": [
              {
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
                "configs": []
              }
            ],
            "sortLimit": 0,
            "interactiveConfig": [],
            "nestedFilter": {},
            "groupBy": [],
            "searchWidgetEnabled": false,
            "widgetSubscribes": []
          },
          {
            "existingId": 8,
            "title": "Tickets By Source",
            "widgetType": "REPORT",
            "type": "CUSTOMIZED",
            "styling": {
              "chart": {
                "colors": [
                  {
                    "type": "SEQUENTIAL",
                    "color": [
                      {
                        "key": "sequential1",
                        "value": {
                          "colors": %w[#061F26 #0a343f #0e4859 #125d72 #16728b #1a86a5 #1e9bbe #22b0d7 #26c4f1 #2ad9ff]
                        },
                        "active": true
                      },
                      {
                        "key": "sequential2",
                        "value": {
                          "colors": %w[#141F07 #21340c #2f4810 #3c5d15 #49721a #57861e #649b23 #71b028 #7fc42c #8cd931]
                        },
                        "active": false
                      },
                      {
                        "key": "sequential3",
                        "value": {
                          "colors": %w[#30140F #502119 #702f23 #903c2d #b04937 #d05741 #f0644b #ff7155 #ff7f5f #ff8c69]
                        },
                        "active": false
                      },
                      {
                        "key": "sequential4",
                        "value": {
                          "color": "rgba(98, 169, 189, 1)",
                          "colors": [
                            "rgba(98, 169, 189, 1)",
                            "#a3ffff",
                            "#e5ffff",
                            "#ffffff",
                            "#ffffff",
                            "#ffffff",
                            "#ffffff",
                            "#ffffff",
                            "#ffffff",
                            "#ffffff"
                          ],
                          "custom": true
                        },
                        "active": false
                      }
                    ]
                  }
                ],
                "custom": true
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
              "bgColor": "rgba(255, 255, 255, 1)",
              "padding": {
                "top": "0",
                "left": "0",
                "right": "0",
                "bottom": "0"
              },
              "showHeader": true
            },
            "resourceId": resource_id_tkt,
            "chartType": "donut",
            "metrics": [
              {
                "source": {
                  "applicationId": application_id,
                  "tenantId": tenant_id
                },
                "applicationId": application_id,
                "function": "COUNT",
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
                "label": "Total Tickets",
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
              }
            ],
            "sortLimit": 0,
            "interactiveConfig": [],
            "nestedFilter": {},
            "groupBy": [
              {
                "attribute": {
                  "id": attribute_helper.fetch_attribute_id('Source')['attributeId']
                }
              }
            ],
            "searchWidgetEnabled": false,
            "widgetSubscribes": []
          },
          {
            "existingId": 9,
            "title": "Received tickets",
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
              "bgColor": "rgba(255, 255, 255, 1)",
              "padding": {
                "top": "0",
                "left": "0",
                "right": "0",
                "bottom": "0"
              },
              "showHeader": false
            },
            "resourceId": resource_id_tkt,
            "chartType": "text",
            "metrics": [
              {
                "source": {
                  "applicationId": application_id,
                  "tenantId": tenant_id
                },
                "applicationId": application_id,
                "function": "COUNT",
                "selectColumn": {
                  "id": attribute_helper.fetch_attribute_id('Received Tickets')['attributeId'],
                  "label": "Received Tickets",
                  "dataType": "Integer",
                  "attributeTypeValue": 8,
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
                  "type": "DERIVED",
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
                "label": "Received Tickets",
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
              }
            ],
            "sortLimit": 0,
            "interactiveConfig": [],
            "nestedFilter": {},
            "groupBy": [],
            "searchWidgetEnabled": false,
            "widgetSubscribes": []
          },
          {
            "existingId": 10,
            "title": "Average First Response Time (in Hours)",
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
              "showHeader": false
            },
            "resourceId": resource_id_tkt,
            "chartType": "text",
            "metrics": [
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
                "label": "Average First Response Time (in Hours)",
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
                    "sortColumn": false,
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
                    "selected": false,
                    "hyperLink": false,
                    "oneToManyCol": false
                  }
                ]
              }
            ],
            "sortLimit": 0,
            "interactiveConfig": [],
            "nestedFilter": {},
            "groupBy": [],
            "searchWidgetEnabled": false,
            "widgetSubscribes": []
          },
          {
            "existingId": 11,
            "title": "Number of Reopens",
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
              "showHeader": false
            },
            "resourceId": resource_id_tkt,
            "chartType": "text",
            "metrics": [
              {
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
                    "sortColumn": false,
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
                    "selected": false,
                    "hyperLink": false,
                    "oneToManyCol": false
                  }
                ]
              }
            ],
            "sortLimit": 0,
            "interactiveConfig": [],
            "nestedFilter": {},
            "groupBy": [],
            "searchWidgetEnabled": false,
            "widgetSubscribes": []
          },
          {
            "existingId": 12,
            "title": "FCR %",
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
              "showHeader": false
            },
            "resourceId": resource_id_tkt,
            "chartType": "text",
            "metrics": [
              {
                "source": {
                  "applicationId": application_id,
                  "tenantId": tenant_id
                },
                "applicationId": application_id,
                "function": "PERCENTAGE",
                "selectColumn": {
                  "id": attribute_helper.fetch_attribute_id('Received Tickets')['attributeId'],
                  "label": "Received Tickets",
                  "dataType": "Integer",
                  "attributeTypeValue": 8,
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
                  "type": "DERIVED",
                  "isHistoricOrTimeSpent": false,
                  "isCustom": false,
                  "filterMandatory": false,
                  "searchEnabled": false,
                  "dependant": false,
                  "userDefined": false,
                  "enumerated": false,
                  "oneToManyCol": false
                },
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
                    "sortColumn": false,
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
                    "selected": false,
                    "hyperLink": false,
                    "oneToManyCol": false
                  }
                ]
              }
            ],
            "sortLimit": 0,
            "interactiveConfig": [],
            "nestedFilter": {
              "filtersMap": {
                "1": {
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
            "title": "Average Resolution time",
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
              "showHeader": false
            },
            "resourceId": resource_id_tkt,
            "chartType": "text",
            "measureUnit": "HOURS",
            "metrics": [
              {
                "source": {
                  "applicationId": application_id,
                  "tenantId": tenant_id
                },
                "applicationId": application_id,
                "function": "AVG",
                "selectColumn": {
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
                "label": "Average Response Time (in Hours)",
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
                    "sortColumn": false,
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
                    "selected": false,
                    "hyperLink": false,
                    "oneToManyCol": false
                  }
                ]
              }
            ],
            "sortLimit": 0,
            "interactiveConfig": [],
            "nestedFilter": {},
            "groupBy": [],
            "searchWidgetEnabled": false,
            "widgetSubscribes": []
          },
          {
            "existingId": 14,
            "title": "Tickets By Type",
            "widgetType": "REPORT",
            "type": "CUSTOMIZED",
            "styling": {
              "chart": {
                "colors": [
                  {
                    "type": "SEQUENTIAL",
                    "color": [
                      {
                        "key": "sequential1",
                        "value": {
                          "colors": %w[#061F26 #0a343f #0e4859 #125d72 #16728b #1a86a5 #1e9bbe #22b0d7 #26c4f1 #2ad9ff]
                        },
                        "active": true
                      },
                      {
                        "key": "sequential2",
                        "value": {
                          "colors": %w[#141F07 #21340c #2f4810 #3c5d15 #49721a #57861e #649b23 #71b028 #7fc42c #8cd931]
                        },
                        "active": false
                      },
                      {
                        "key": "sequential3",
                        "value": {
                          "colors": %w[#30140F #502119 #702f23 #903c2d #b04937 #d05741 #f0644b #ff7155 #ff7f5f #ff8c69]
                        },
                        "active": false
                      },
                      {
                        "key": "sequential4",
                        "value": {
                          "color": "rgba(98, 169, 189, 1)",
                          "colors": [
                            "rgba(98, 169, 189, 1)",
                            "#a3ffff",
                            "#e5ffff",
                            "#ffffff",
                            "#ffffff",
                            "#ffffff",
                            "#ffffff",
                            "#ffffff",
                            "#ffffff",
                            "#ffffff"
                          ],
                          "custom": true
                        },
                        "active": false
                      }
                    ]
                  }
                ],
                "custom": true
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
              "bgColor": "rgba(255, 255, 255, 1)",
              "padding": {
                "top": "0",
                "left": "0",
                "right": "0",
                "bottom": "0"
              },
              "showHeader": true
            },
            "resourceId": resource_id_tkt,
            "chartType": "donut",
            "metrics": [
              {
                "source": {
                  "applicationId": application_id,
                  "tenantId": tenant_id
                },
                "applicationId": application_id,
                "function": "COUNT",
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
                "label": "Total Tickets",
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
                      "id": attribute_helper.fetch_attribute_id('Type')['attributeId'],
                      "label": "Type",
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
                      "fetchCustom": true,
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
                    "label": "Type",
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
                    "sortColumn": false,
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
              }
            ],
            "sortLimit": 0,
            "interactiveConfig": [],
            "nestedFilter": {},
            "groupBy": [
              {
                "attribute": {
                  "id": attribute_helper.fetch_attribute_id('Type')['attributeId']
                }
              }
            ],
            "searchWidgetEnabled": false,
            "widgetSubscribes": []
          },
          {
            "existingId": 15,
            "title": "Average Resolution Time (in Hours)",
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
              "showHeader": false
            },
            "resourceId": resource_id_tkt,
            "chartType": "text",
            "metrics": [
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
                "reportId": 15,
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
                "label": "Average Resolution Time (in Hours)",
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
                    "sortColumn": false,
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
                    "selected": false,
                    "hyperLink": false,
                    "oneToManyCol": false
                  }
                ]
              }
            ],
            "sortLimit": 0,
            "interactiveConfig": [],
            "nestedFilter": {},
            "groupBy": [],
            "searchWidgetEnabled": false,
            "widgetSubscribes": []
          }
        ],
        "name": "Tickets Report: Service Desk At A Glance",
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
            "title": "Helpdesk At A Glance",
            "layout": [
              {
                "i": "9",
                "x": 0,
                "y": 1,
                "w": 2,
                "h": 2
              },
              {
                "i": "2",
                "x": 2,
                "y": 1,
                "w": 2,
                "h": 2
              },
              {
                "i": "4",
                "x": 4,
                "y": 1,
                "w": 2,
                "h": 2
              },
              {
                "i": "10",
                "x": 8,
                "y": 1,
                "w": 2,
                "h": 2
              },
              {
                "i": "15",
                "x": 10,
                "y": 1,
                "w": 2,
                "h": 2
              },
              {
                "i": "13",
                "x": 6,
                "y": 1,
                "w": 2,
                "h": 2
              },
              {
                "i": "3",
                "x": 0,
                "y": 3,
                "w": 2,
                "h": 2
              },
              {
                "i": "7",
                "x": 2,
                "y": 3,
                "w": 2,
                "h": 2
              },
              {
                "i": "11",
                "x": 4,
                "y": 3,
                "w": 2,
                "h": 2
              },
              {
                "i": "6",
                "x": 6,
                "y": 3,
                "w": 2,
                "h": 2
              },
              {
                "i": "5",
                "x": 8,
                "y": 3,
                "w": 2,
                "h": 2
              },
              {
                "i": "12",
                "x": 10,
                "y": 3,
                "w": 2,
                "h": 2
              },
              {
                "i": "8",
                "x": 0,
                "y": 6,
                "w": 4,
                "h": 6
              },
              {
                "i": "1",
                "x": 8,
                "y": 6,
                "w": 4,
                "h": 6
              },
              {
                "i": "14",
                "x": 4,
                "y": 6,
                "w": 4,
                "h": 6
              }
            ],
            "reportIds": [
              {
                "id": 9
              },
              {
                "id": 2
              },
              {
                "id": 4
              },
              {
                "id": 10
              },
              {
                "id": 15
              },
              {
                "id": 13
              },
              {
                "id": 3
              },
              {
                "id": 7
              },
              {
                "id": 11
              },
              {
                "id": 6
              },
              {
                "id": 5
              },
              {
                "id": 12
              },
              {
                "id": 8
              },
              {
                "id": 14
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
            "applyDateRangeDimensionToPageReports": true,
            "styling": {
              "bgColor": "rgba(255, 255, 255, 1)",
              "widget": {
                "border": "ALL",
                "opacity": 100,
                "borderRadius": "4",
                "borderWeight": "1",
                "borderColor": "rgba(230, 232, 235, 1)",
                "borderStyle": "1",
                "bgColor": "rgba(255, 255, 255, 1)"
              },
              "showHeader": false,
              "header": {
                "color": "rgba(17, 19, 21, 1)"
              }
            }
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

    def transform_payload(payload, params = {})
      return if params.blank?
      payload[:name] = params[:name]
      payload[:nestedFilter][:filtersMap] = params[:filters_map] if params[:filters_map].present?
      payload[:nestedFilter][:equation] = params[:equation] if params[:equation].present?
    end
  end
end
