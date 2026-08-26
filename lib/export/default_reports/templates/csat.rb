# frozen_string_literal: true
class Export::DefaultReports::Templates::Csat
  class << self
    def payload(user, attribute_helper, _report_type)
      base_payload(user, attribute_helper, 'Find out how happy your customers were by the support they received')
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
            "title": "Satisfaction Report",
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
                "label": "Total Tickets",
                "sortIndex": 1,
                "isHistoricOrTimeSpent": false,
                "nestedFilter": {
                  "filtersMap": {
                    "1": {
                      "attribute": {
                        "id": attribute_helper.fetch_attribute_id('Resolved Date')['attributeId']
                      },
                      "operator": "DATE_RANGE_DIMENSION",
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
                  "id": attribute_helper.fetch_attribute_id('rating')['attributeId']
                },
                "association": {
                  "1": {
                    "id": attribute_helper.fetch_attribute_id('rating')['association_id']
                  }
                }
              }
            ],
            "searchWidgetEnabled": false,
            "widgetSubscribes": []
          },
          {
            "existingId": 2,
            "title": "Satisfaction Report",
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
                "label": "Responses",
                "sortIndex": 1,
                "isHistoricOrTimeSpent": false,
                "nestedFilter": {
                  "filtersMap": {
                    "1": {
                      "attribute": {
                        "id": attribute_helper.fetch_attribute_id('Resolved Date')['attributeId']
                      },
                      "operator": "DATE_RANGE_DIMENSION"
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
                    "width": 152.07,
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
                    "association": {
                      "1": {
                        "id": attribute_helper.fetch_attribute_id('rating')['association_id']
                      }
                    },
                    "attribute": {
                      "id": attribute_helper.fetch_attribute_id('rating')['attributeId'],
                      "label": "Rating",
                      "dataType": "String",
                      "resource": {
                        "id": attribute_helper.fetch_attribute_id('survey_result')['resourceId'],
                        "applicationId": application_id,
                        "physicalResource": {
                          "name": "latest_ticket_survey_result"
                        },
                        "custom": false
                      },
                      "fetchCustom": false,
                      "type": "LOOKUP",
                      "isHistoricOrTimeSpent": false,
                      "isCustom": false,
                      "filterMandatory": false,
                      "searchEnabled": true,
                      "dependant": false,
                      "userDefined": false,
                      "enumerated": false,
                      "oneToManyCol": false
                    },
                    "label": "Rating",
                    "index": 2,
                    "width": 144.32,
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
                      "id": attribute_helper.fetch_attribute_id('Subject')['attributeId'],
                      "label": "Subject",
                      "dataType": "String",
                      "attributeTypeValue": 7,
                      "resource": {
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
                    "label": "Subject",
                    "index": 3,
                    "width": 249.828,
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
                    "index": 4,
                    "width": 139.32,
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
                    "association": {
                      "1": {
                        "id": attribute_helper.fetch_attribute_id('short_text_response')['association_id']
                      }
                    },
                    "attribute": {
                      "id": attribute_helper.fetch_attribute_id('short_text_response')['attributeId'],
                      "label": "Short Text Response",
                      "dataType": "String",
                      "attributeTypeValue": 4,
                      "resource": {
                        "id": attribute_helper.fetch_attribute_id('survey_result')['resourceId'],
                        "applicationId": application_id,
                        "physicalResource": {
                          "name": "latest_ticket_survey_result"
                        },
                        "custom": false
                      },
                      "association": {
                        "label": "survey result",
                        "id": attribute_helper.fetch_attribute_id('survey_result')['attributeId'],
                        "resource": {
                          "id": attribute_helper.fetch_resource_id('survey_question_results'),
                          "applicationId": application_id,
                          "label": "Survey Question",
                          "physicalResource": {
                            "name": "survey_question_results"
                          },
                          "custom": false
                        },
                        "name": "account_id_survey_result_id",
                        "type": "ONE_TO_MANY"
                      },
                      "fetchCustom": false,
                      "type": "LOOKUP",
                      "isHistoricOrTimeSpent": false,
                      "description": "",
                      "isCustom": false,
                      "filterMandatory": false,
                      "searchEnabled": false,
                      "dependant": false,
                      "userDefined": false,
                      "enumerated": false,
                      "oneToManyCol": true
                    },
                    "label": "Short Text Response",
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
              },
              {
                "id": 2541577,
                "source": {
                  "applicationId": application_id,
                  "tenantId": tenant_id
                },
                "applicationId": application_id,
                "function": "PERCENTAGE",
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
                "label": "Tickets Percentage",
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
                "configs": []
              }
            ],
            "sortLimit": 0,
            "interactiveConfig": [
              {
                "type": "groupBy",
                "eqIndex": 1,
                "sortIndex": 1
              }
            ],
            "nestedFilter": {},
            "groupBy": [
              {
                "attribute": {
                  "id": attribute_helper.fetch_attribute_id('agent_id')['attributeId']
                },
                "association": {
                  "1": {
                    "id": attribute_helper.fetch_attribute_id('agent_id')['association_id']
                  }
                }
              },
              {
                "attribute": {
                  "id": attribute_helper.fetch_attribute_id('rating')['attributeId']
                },
                "association": {
                  "1": {
                    "id": attribute_helper.fetch_attribute_id('rating')['association_id']
                  }
                }
              }
            ],
            "searchWidgetEnabled": false,
            "widgetSubscribes": []
          }
        ],
        "name": "Tickets Report: Customer Satisfaction Report",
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
            "title": "Customer Satisfaction Report",
            "layout": [
              {
                "i": "1",
                "x": 0,
                "y": 0,
                "w": 5,
                "h": 4
              },
              {
                "i": "2",
                "x": 0,
                "y": 4,
                "w": 12,
                "h": 8
              }
            ],
            "reportIds": [
              {
                "id": 1
              },
              {
                "id": 2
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
                "id": attribute_helper.fetch_attribute_id('survey_name')['attributeId']
              },
              "association": {
                "1": {
                  "id": attribute_helper.fetch_attribute_id('survey_name')['association_id']
                }
              },
              "operator": "IS",
              "filterValue": {
                "type": "SINGLE",
                "value": Survey.active&.name || 'Default Survey'# account scope is mandated in it and would fail with current account is set to nil
              },
              "global": false,
              "restricted": false
            },
            "2": {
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
          "equation": "((1)A(2))",
          "nestedFilterModule": "REPORTGROUP",
          "updatable": true,
          "empty": false
        }
      }
    end
  end
end
