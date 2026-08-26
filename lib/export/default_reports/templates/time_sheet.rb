# frozen_string_literal: true
class Export::DefaultReports::Templates::TimeSheet
  class << self
    def payload(user, attribute_helper, _report_type)
      base_payload(user, attribute_helper, 'Find out the total number of billable and non-billable hours put in by agents')
    end

    private

    def base_payload(user, attribute_helper, description)
      resource_id_tkt = attribute_helper.fetch_resource_id('helpdesk_ticket')
      resource_id_ts = attribute_helper.fetch_resource_id('helpdesk_timesheet')
      ts_attr_helper = Export::CustomReports::AttributeMapper::TimesheetAttributeMapper.new
      application_id = Export::CustomReports::Constants::Common::ANALYTIC_APPLICATION_ID
      tenant_id = Account.current.id

      {
        "widgets": [
          {
            "existingId": 1,
            "title": "Time Entries",
            "widgetType": "REPORT",
            "type": "CUSTOMIZED",
            "resourceId": resource_id_ts,
            "chartType": "tabular",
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
                  "id": resource_id_ts,
                  "applicationId": application_id,
                  "label": "Timesheet",
                  "physicalResource": {
                    "name": "helpdesk_timesheet"
                  },
                  "associationCount": 2,
                  "custom": false
                },
                "performanceMetric": false,
                "isSelected": false,
                "isDerived": false,
                "isCollapse": false,
                "label": "Total Timesheet",
                "sortIndex": 1,
                "isHistoricOrTimeSpent": false,
                "nestedFilter": {
                  "filtersMap": {
                    "1": {
                      "attribute": {
                        "id": ts_attr_helper.fetch_attribute_id('Executed Date')['attributeId']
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
                        "id": ts_attr_helper.fetch_attribute_id('ticket_id')['association_id']
                      },
                      "2": {
                        "id": attribute_helper.fetch_attribute_id('department_id')['association_id']
                      }
                    },
                    "attribute": {
                      "id": attribute_helper.fetch_attribute_id('department_id')['attributeId'],
                      "label": "Name",
                      "dataType": "String",
                      "resource": {
                        "id": attribute_helper.fetch_resource_id('helpdesk_department'),
                        "applicationId": application_id,
                        "label": "Department",
                        "physicalResource": {
                          "id": attribute_helper.fetch_resource_id('helpdesk_department'),
                          "name": "helpdesk_department"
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
                    "label": "Name",
                    "index": 1,
                    "width": 139.969,
                    "resourceId": resource_id_ts,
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
                        "id": ts_attr_helper.fetch_attribute_id('ticket_id')['association_id']
                      }
                    },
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
                    "index": 2,
                    "width": 269.422,
                    "resourceId": resource_id_ts,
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
                    "association": {
                      "1": {
                        "id": ts_attr_helper.fetch_attribute_id('ticket_id')['association_id']
                      }
                    },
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
                    "resourceId": resource_id_ts,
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
                      "id": ts_attr_helper.fetch_attribute_id('Note')['attributeId'],
                      "label": "Note",
                      "dataType": "String",
                      "attributeTypeValue": 4,
                      "resource": {
                        "id": resource_id_ts,
                        "applicationId": application_id,
                        "label": "Timesheet",
                        "physicalResource": {
                          "name": "helpdesk_timesheet"
                        },
                        "associationCount": 2,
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
                    "label": "Note",
                    "index": 4,
                    "width": 170.133,
                    "resourceId": resource_id_ts,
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
                      "id": ts_attr_helper.fetch_attribute_id('Created Date')['attributeId'],
                      "label": "Created Date",
                      "dataType": "Timestamp",
                      "resource": {
                        "id": resource_id_ts,
                        "applicationId": application_id,
                        "label": "Timesheet",
                        "physicalResource": {
                          "name": "helpdesk_timesheet"
                        },
                        "associationCount": 2,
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
                    "index": 5,
                    "resourceId": resource_id_ts,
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
                    "association": {
                      "1": {
                        "id": ts_attr_helper.fetch_attribute_id('user_name')['association_id']
                      }
                    },
                    "attribute": {
                      "id": ts_attr_helper.fetch_attribute_id('user_name')['attributeId'],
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
                    "index": 6,
                    "resourceId": resource_id_ts,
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
                    "association": {
                      "1": {
                        "id": ts_attr_helper.fetch_attribute_id('ticket_id')['association_id']
                      },
                      "2": {
                        "id": attribute_helper.fetch_attribute_id('group_id')['association_id']
                      }
                    },
                    "attribute": {
                      "id": attribute_helper.fetch_attribute_id('group_id')['attributeId'],
                      "label": "Name",
                      "dataType": "String",
                      "resource": {
                        "id": attribute_helper.fetch_resource_id('helpdesk_group'),
                        "applicationId": application_id,
                        "label": "Groups",
                        "physicalResource": {
                          "id": attribute_helper.fetch_resource_id('helpdesk_group'),
                          "name": "helpdesk_group"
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
                    "label": "Name",
                    "index": 7,
                    "resourceId": resource_id_ts,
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
                      "id": ts_attr_helper.fetch_attribute_id('Total Hours')['attributeId'],
                      "label": "Total Hours",
                      "dataType": "Long",
                      "measureUnit": "SECONDS",
                      "resource": {
                        "id": resource_id_ts,
                        "applicationId": application_id,
                        "label": "Timesheet",
                        "physicalResource": {
                          "name": "helpdesk_timesheet"
                        },
                        "associationCount": 2,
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
                    "label": "Total Hours",
                    "index": 8,
                    "resourceId": resource_id_ts,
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
                  "id": attribute_helper.fetch_attribute_id('department_id')['attributeId']
                },
                "association": {
                  "1": {
                    "id": ts_attr_helper.fetch_attribute_id('ticket_id')['association_id']
                  },
                  "2": {
                    "id": attribute_helper.fetch_attribute_id('department_id')['association_id']
                  }
                }
              }
            ],
            "searchWidgetEnabled": false,
            "widgetSubscribes": []
          },
          {
            "existingId": 2,
            "title": "Summary",
            "widgetType": "REPORT",
            "type": "CUSTOMIZED",
            "resourceId": resource_id_ts,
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
                  "id": ts_attr_helper.fetch_attribute_id('Total Hours')['attributeId'],
                  "label": "Total Hours",
                  "dataType": "Long",
                  "measureUnit": "SECONDS",
                  "resource": {
                    "id": resource_id_ts,
                    "applicationId": application_id,
                    "label": "Timesheet",
                    "physicalResource": {
                      "name": "helpdesk_timesheet"
                    },
                    "associationCount": 2,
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
                  "id": resource_id_ts,
                  "applicationId": application_id,
                  "label": "Timesheet",
                  "physicalResource": {
                    "name": "helpdesk_timesheet"
                  },
                  "associationCount": 2,
                  "custom": false
                },
                "performanceMetric": false,
                "isSelected": false,
                "isDerived": false,
                "isCollapse": false,
                "label": "Hours Tracked",
                "sortIndex": 1,
                "isHistoricOrTimeSpent": false,
                "nestedFilter": {
                  "filtersMap": {
                    "1": {
                      "attribute": {
                        "id": ts_attr_helper.fetch_attribute_id('Executed Date')['attributeId']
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
                "source": {
                  "applicationId": application_id,
                  "tenantId": tenant_id
                },
                "applicationId": application_id,
                "function": "SUM",
                "selectColumn": {
                  "id": ts_attr_helper.fetch_attribute_id('Billable Hours')['attributeId'],
                  "label": "Billable Hours",
                  "dataType": "Long",
                  "attributeTypeValue": 8,
                  "measureUnit": "SECONDS",
                  "resource": {
                    "id": resource_id_ts,
                    "applicationId": application_id,
                    "label": "Timesheet",
                    "physicalResource": {
                      "name": "helpdesk_timesheet"
                    },
                    "associationCount": 2,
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
                  "id": resource_id_ts,
                  "applicationId": application_id,
                  "label": "Timesheet",
                  "physicalResource": {
                    "name": "helpdesk_timesheet"
                  },
                  "associationCount": 2,
                  "custom": false
                },
                "performanceMetric": false,
                "isSelected": false,
                "isDerived": false,
                "isCollapse": false,
                "label": "Billable Hours",
                "sortIndex": 2,
                "isHistoricOrTimeSpent": false,
                "nestedFilter": {
                  "filtersMap": {
                    "1": {
                      "attribute": {
                        "id": ts_attr_helper.fetch_attribute_id('Executed Date')['attributeId']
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
                "source": {
                  "applicationId": application_id,
                  "tenantId": tenant_id
                },
                "applicationId": application_id,
                "function": "SUM",
                "selectColumn": {
                  "id": ts_attr_helper.fetch_attribute_id('Non Billable Hours')['attributeId'],
                  "label": "Non Billable Hours",
                  "dataType": "Long",
                  "attributeTypeValue": 8,
                  "measureUnit": "SECONDS",
                  "resource": {
                    "id": resource_id_ts,
                    "applicationId": application_id,
                    "label": "Timesheet",
                    "physicalResource": {
                      "name": "helpdesk_timesheet"
                    },
                    "associationCount": 2,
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
                  "id": resource_id_ts,
                  "applicationId": application_id,
                  "label": "Timesheet",
                  "physicalResource": {
                    "name": "helpdesk_timesheet"
                  },
                  "associationCount": 2,
                  "custom": false
                },
                "performanceMetric": false,
                "isSelected": false,
                "isDerived": false,
                "isCollapse": false,
                "label": "Non Billable Hours",
                "sortIndex": 3,
                "isHistoricOrTimeSpent": false,
                "nestedFilter": {
                  "filtersMap": {
                    "1": {
                      "attribute": {
                        "id": ts_attr_helper.fetch_attribute_id('Executed Date')['attributeId']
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
            "existingId": 3,
            "title": "BILLABLE VS NON-BILLABLE",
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
                        "active": false
                      },
                      {
                        "key": "palette2",
                        "value": {
                          "colors": [
                            "rgba(102, 157, 70, 1)",
                            "rgba(187, 187, 187, 1)"
                          ],
                          "custom": true
                        },
                        "active": true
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
              "padding": {
                "top": "0",
                "left": "0",
                "right": "0",
                "bottom": "0"
              },
              "showHeader": true
            },
            "resourceId": resource_id_ts,
            "chartType": "pie",
            "metrics": [
              {
                "source": {
                  "applicationId": application_id,
                  "tenantId": tenant_id
                },
                "applicationId": application_id,
                "function": "COUNT",
                "reportId": 3,
                "resource": {
                  "id": resource_id_ts,
                  "applicationId": application_id,
                  "label": "Timesheet",
                  "physicalResource": {
                    "name": "helpdesk_timesheet"
                  },
                  "associationCount": 2,
                  "custom": false
                },
                "performanceMetric": false,
                "isSelected": false,
                "isDerived": false,
                "isCollapse": false,
                "label": "Total Timesheet",
                "sortIndex": 1,
                "isHistoricOrTimeSpent": false,
                "nestedFilter": {
                  "filtersMap": {
                    "1": {
                      "attribute": {
                        "id": ts_attr_helper.fetch_attribute_id('Executed Date')['attributeId']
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
                  "id": ts_attr_helper.fetch_attribute_id('Billable')['attributeId']
                }
              }
            ],
            "searchWidgetEnabled": false,
            "widgetSubscribes": []
          },
          {
            "existingId": 4,
            "title": "Time sheet - Total Hours",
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
            "resourceId": resource_id_ts,
            "chartType": "sheet_table",
            "measureUnit": "HOURS",
            "metrics": [
              {
                "source": {
                  "applicationId": application_id,
                  "tenantId": tenant_id
                },
                "applicationId": application_id,
                "function": "SUM",
                "selectColumn": {
                  "id": ts_attr_helper.fetch_attribute_id('Total Hours')['attributeId'],
                  "label": "Total Hours",
                  "dataType": "Long",
                  "measureUnit": "SECONDS",
                  "resource": {
                    "id": resource_id_ts,
                    "applicationId": application_id,
                    "label": "Timesheet",
                    "physicalResource": {
                      "name": "helpdesk_timesheet"
                    },
                    "associationCount": 2,
                    "custom": false,
                    "deletedCustomResource": false
                  },
                  "fetchCustom": false,
                  "type": "DIRECT",
                  "isHistoricOrTimeSpent": false,
                  "filterMandatory": false,
                  "searchEnabled": false,
                  "dependant": false,
                  "userDefined": false,
                  "enumerated": false,
                  "deletedCustomField": false,
                  "oneToManyCol": false
                },
                "reportId": 4,
                "resource": {
                  "id": resource_id_ts,
                  "applicationId": application_id,
                  "label": "Timesheet",
                  "physicalResource": {
                    "name": "helpdesk_timesheet"
                  },
                  "associationCount": 2,
                  "custom": false
                },
                "performanceMetric": false,
                "isSelected": false,
                "isDerived": false,
                "isCollapse": false,
                "label": "Total Timesheet",
                "sortIndex": 1,
                "isHistoricOrTimeSpent": false,
                "nestedFilter": {
                  "filtersMap": {
                    "1": {
                      "attribute": {
                        "id": ts_attr_helper.fetch_attribute_id('Executed Date')['attributeId']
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
                        "id": ts_attr_helper.fetch_attribute_id('ticket_id')['association_id']
                      },
                      "2": {
                        "id": attribute_helper.fetch_attribute_id('department_id')['association_id']
                      }
                    },
                    "attribute": {
                      "id": attribute_helper.fetch_attribute_id('department_id')['attributeId'],
                      "label": "Name",
                      "dataType": "String",
                      "resource": {
                        "id": attribute_helper.fetch_resource_id('helpdesk_department'),
                        "applicationId": application_id,
                        "label": "Department",
                        "physicalResource": {
                          "id": attribute_helper.fetch_resource_id('helpdesk_department'),
                          "name": "helpdesk_department"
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
                    "label": "Name",
                    "index": 1,
                    "resourceId": resource_id_ts,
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
                        "id": ts_attr_helper.fetch_attribute_id('ticket_id')['association_id']
                      }
                    },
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
                    "index": 2,
                    "width": 269.422,
                    "resourceId": resource_id_ts,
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
                    "association": {
                      "1": {
                        "id": ts_attr_helper.fetch_attribute_id('ticket_id')['association_id']
                      }
                    },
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
                    "resourceId": resource_id_ts,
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
                      "id": ts_attr_helper.fetch_attribute_id('Note')['attributeId'],
                      "label": "Note",
                      "dataType": "String",
                      "attributeTypeValue": 4,
                      "resource": {
                        "id": resource_id_ts,
                        "applicationId": application_id,
                        "label": "Timesheet",
                        "physicalResource": {
                          "name": "helpdesk_timesheet"
                        },
                        "associationCount": 2,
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
                    "label": "Note",
                    "index": 4,
                    "width": 170.133,
                    "resourceId": resource_id_ts,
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
                      "id": ts_attr_helper.fetch_attribute_id('Created Date')['attributeId'],
                      "label": "Created Date",
                      "dataType": "Timestamp",
                      "resource": {
                        "id": resource_id_ts,
                        "applicationId": application_id,
                        "label": "Timesheet",
                        "physicalResource": {
                          "name": "helpdesk_timesheet"
                        },
                        "associationCount": 2,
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
                    "index": 5,
                    "resourceId": resource_id_ts,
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
                    "association": {
                      "1": {
                        "id": ts_attr_helper.fetch_attribute_id('user_name')['association_id']
                      }
                    },
                    "attribute": {
                      "id": ts_attr_helper.fetch_attribute_id('user_name')['attributeId'],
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
                    "index": 6,
                    "resourceId": resource_id_ts,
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
                    "association": {
                      "1": {
                        "id": ts_attr_helper.fetch_attribute_id('ticket_id')['association_id']
                      },
                      "2": {
                        "id": attribute_helper.fetch_attribute_id('group_id')['association_id']
                      }
                    },
                    "attribute": {
                      "id": attribute_helper.fetch_attribute_id('group_id')['attributeId'],
                      "label": "Name",
                      "dataType": "String",
                      "resource": {
                        "id": attribute_helper.fetch_resource_id('helpdesk_group'),
                        "applicationId": application_id,
                        "label": "Groups",
                        "physicalResource": {
                          "id": attribute_helper.fetch_resource_id('helpdesk_group'),
                          "name": "helpdesk_group"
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
                    "label": "Name",
                    "index": 7,
                    "resourceId": resource_id_ts,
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
                      "id": ts_attr_helper.fetch_attribute_id('Total Hours')['attributeId'],
                      "label": "Total Hours",
                      "dataType": "Long",
                      "measureUnit": "SECONDS",
                      "resource": {
                        "id": resource_id_ts,
                        "applicationId": application_id,
                        "label": "Timesheet",
                        "physicalResource": {
                          "name": "helpdesk_timesheet"
                        },
                        "associationCount": 2,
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
                    "label": "Total Hours",
                    "index": 8,
                    "resourceId": resource_id_ts,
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
                  "id": attribute_helper.fetch_attribute_id('department_id')['attributeId']
                },
                "association": {
                  "1": {
                    "id": ts_attr_helper.fetch_attribute_id('ticket_id')['association_id']
                  },
                  "2": {
                    "id": attribute_helper.fetch_attribute_id('department_id')['association_id']
                  }
                }
              }
            ],
            "searchWidgetEnabled": false,
            "widgetSubscribes": []
          }
        ],
        "name": "Tickets Report: Time Sheet Report",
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
        "resourceId": resource_id_ts,
        "layout": [
          {
            "title": "Time Sheet Report",
            "layout": [
              {
                "i": "2",
                "x": 0,
                "y": 0,
                "w": 9,
                "h": 3
              },
              {
                "i": "3",
                "x": 9,
                "y": 0,
                "w": 3,
                "h": 3
              },
              {
                "i": "1",
                "x": 3,
                "y": 4,
                "w": 9,
                "h": 8
              },
              {
                "i": "4",
                "x": 0,
                "y": 4,
                "w": 3,
                "h": 8
              }
            ],
            "reportIds": [
              {
                "id": 2
              },
              {
                "id": 3
              },
              {
                "id": 1,
                "sync": true
              },
              {
                "id": 4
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
