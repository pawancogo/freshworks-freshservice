# frozen_string_literal: true

class Export::DefaultReports::Widgets::HdPerfAnalysis::TicketsAssignment
  def self.get_widget(acc_id, tkt_attribute_obj)
    resource_id_tkt = tkt_attribute_obj.fetch_resource_id('helpdesk_ticket')
    application_id = Export::CustomReports::Constants::Common::ANALYTIC_APPLICATION_ID
    {
      "existingId": 214,
      "title": 'Tickets Assignment',
      "widgetType": 'REPORT',
      "type": 'CUSTOMIZED',
      "resourceId": resource_id_tkt,
      "chartType": 'line',
      "metrics": [
        {
          "source": {
            "applicationId": application_id,
            "tenantId": acc_id,
            "active": true
          },
          "applicationId": application_id,
          "function": 'COUNT',
          "reportId": 214,
          "resource": {
            "id": resource_id_tkt,
            "applicationId": application_id,
            "label": 'Tickets',
            "physicalResource": {
              "id": resource_id_tkt,
              "name": 'helpdesk_ticket'
            },
          },
          "label": 'Ticket Assignments',
          "sortIndex": 1,
          "nestedFilter": {
            "filtersMap": {
              "1": {
                "attribute": {
                  "id": tkt_attribute_obj.fetch_attribute_id('Assigned Date')['attributeId'],
                },
                "operator": 'DATE_RANGE_DIMENSION',
              },
              "2": {
                "attribute": {
                  "id": tkt_attribute_obj.fetch_attribute_id('agent_id')['attributeId'],
                },
                "association": {
                  "1": {
                    "id": tkt_attribute_obj.fetch_attribute_id('agent_id')['association_id'],
                  }
                },
                "operator": 'IS_NOT_EMPTY',
              }
            },
            "equation": '(1A2)',
            "nestedFilterModule": 'METRIC',
            "updatable": true,
          },
          "configs": [
            {
              "attribute": {
                "id": tkt_attribute_obj.fetch_attribute_id('Date Range')['attributeId'],
                "label": 'Date Range',
                "dataType": 'Timestamp',
                "type": 'DATEFILTER',
              },
              "label": 'Date Range',
              "index": 1,
              "resourceId": resource_id_tkt,
              "sortType": 'asc',
              "groupByColumn": true,
              "sortColumn": true,
            },
            {
              "attribute": {
                "id": tkt_attribute_obj.fetch_attribute_id('Last Updated Date')['attributeId'],
                "label": 'Last Updated Date',
                "dataType": 'Timestamp',
                "resource": {
                  "id": resource_id_tkt,
                  "applicationId": application_id,
                  "label": 'Tickets',
                  "physicalResource": {
                    "id": resource_id_tkt,
                    "name": 'helpdesk_ticket'
                  },
                },
                "type": 'DIRECT',
              },
              "label": 'Last Updated Date',
              "index": 2,
              "resourceId": resource_id_tkt,
            },
            {
              "attribute": {
                "id": tkt_attribute_obj.fetch_attribute_id('Urgency')['attributeId'],
                "label": 'Urgency',
                "dataType": 'String',
                "resource": {
                  "id": resource_id_tkt,
                  "applicationId": application_id,
                  "label": 'Tickets',
                  "physicalResource": {
                    "id": resource_id_tkt,
                    "name": 'helpdesk_ticket'
                  },
                },
                "type": 'DIRECT',
                "enumerated": true,
              },
              "label": 'Urgency',
              "index": 3,
              "resourceId": resource_id_tkt,
            },
            {
              "attribute": {
                "id": tkt_attribute_obj.fetch_attribute_id('First Response Date')['attributeId'],
                "label": 'First Response Date',
                "dataType": 'Timestamp',
                "resource": {
                  "id": resource_id_tkt,
                  "applicationId": application_id,
                  "label": 'Tickets',
                  "physicalResource": {
                    "id": resource_id_tkt,
                    "name": 'helpdesk_ticket'
                  },
                },
                "type": 'DIRECT',
              },
              "label": 'First Response Date',
              "index": 4,
              "resourceId": resource_id_tkt,
            },
            {
              "attribute": {
                "id": tkt_attribute_obj.fetch_attribute_id('Item Category')['attributeId'],
                "label": 'Item Category',
                "dataType": 'String',
                "resource": {
                  "id": resource_id_tkt,
                  "applicationId": application_id,
                  "label": 'Tickets',
                  "physicalResource": {
                    "id": resource_id_tkt,
                    "name": 'helpdesk_ticket'
                  },
                },
                "type": 'DIRECT',
                "enumerated": true,
              },
              "label": 'Item Category',
              "index": 5,
              "resourceId": resource_id_tkt,
            },
            {
              "attribute": {
                "id": tkt_attribute_obj.fetch_attribute_id('Child Tickets Count')['attributeId'],
                "label": 'Child Tickets Count',
                "dataType": 'Integer',
                "resource": {
                  "id": resource_id_tkt,
                  "applicationId": application_id,
                  "label": 'Tickets',
                  "physicalResource": {
                    "id": resource_id_tkt,
                    "name": 'helpdesk_ticket'
                  },
                },
                "type": 'DIRECT',
              },
              "label": 'Child Tickets Count',
              "index": 6,
              "resourceId": resource_id_tkt,
            }
          ]
        },
        {
          "source": {
            "applicationId": application_id,
            "tenantId": acc_id,
            "active": true
          },
          "applicationId": application_id,
          "function": 'COUNT',
          "reportId": 214,
          "resource": {
            "id": resource_id_tkt,
            "applicationId": application_id,
            "label": 'Tickets',
            "physicalResource": {
              "id": resource_id_tkt,
              "name": 'helpdesk_ticket'
            },
          },
          "label": 'Number of Reassignments',
          "sortIndex": 2,
          "nestedFilter": {
            "filtersMap": {
              "1": {
                "attribute": {
                  "id": tkt_attribute_obj.fetch_attribute_id('Assigned Date')['attributeId'],
                },
                "operator": 'DATE_RANGE_DIMENSION',
              },
              "2": {
                "attribute": {
                  "id": tkt_attribute_obj.fetch_attribute_id('Agent Reassign Count')['attributeId'],
                },
                "operator": 'GREATER_THAN',
                "filterValue": {
                  "type": 'SINGLE',
                  "value": '0'
                },
              }
            },
            "equation": '(1A2)',
            "nestedFilterModule": 'METRIC',
            "updatable": true,
          },
          "configs": [
            {
              "attribute": {
                "id": tkt_attribute_obj.fetch_attribute_id('Date Range')['attributeId'],
                "label": 'Date Range',
                "dataType": 'Timestamp',
                "type": 'DATEFILTER',
              },
              "label": 'Date Range',
              "index": 1,
              "resourceId": resource_id_tkt,
              "sortType": 'asc',
              "groupByColumn": true,
              "sortColumn": true,
            },
            {
              "attribute": {
                "id": tkt_attribute_obj.fetch_attribute_id('Last Updated Date')['attributeId'],
                "label": 'Last Updated Date',
                "dataType": 'Timestamp',
                "resource": {
                  "id": resource_id_tkt,
                  "applicationId": application_id,
                  "label": 'Tickets',
                  "physicalResource": {
                    "id": resource_id_tkt,
                    "name": 'helpdesk_ticket'
                  },
                },
                "type": 'DIRECT',
              },
              "label": 'Last Updated Date',
              "index": 2,
              "resourceId": resource_id_tkt,
            },
            {
              "attribute": {
                "id": tkt_attribute_obj.fetch_attribute_id('Urgency')['attributeId'],
                "label": 'Urgency',
                "dataType": 'String',
                "resource": {
                  "id": resource_id_tkt,
                  "applicationId": application_id,
                  "label": 'Tickets',
                  "physicalResource": {
                    "id": resource_id_tkt,
                    "name": 'helpdesk_ticket'
                  },
                },
                "type": 'DIRECT',
                "enumerated": true,
              },
              "label": 'Urgency',
              "index": 3,
              "resourceId": resource_id_tkt,
            },
            {
              "attribute": {
                "id": tkt_attribute_obj.fetch_attribute_id('First Response Date')['attributeId'],
                "label": 'First Response Date',
                "dataType": 'Timestamp',
                "resource": {
                  "id": resource_id_tkt,
                  "applicationId": application_id,
                  "label": 'Tickets',
                  "physicalResource": {
                    "id": resource_id_tkt,
                    "name": 'helpdesk_ticket'
                  },
                },
                "type": 'DIRECT',
              },
              "label": 'First Response Date',
              "index": 4,
              "resourceId": resource_id_tkt,
            },
            {
              "attribute": {
                "id": tkt_attribute_obj.fetch_attribute_id('Item Category')['attributeId'],
                "label": 'Item Category',
                "dataType": 'String',
                "resource": {
                  "id": resource_id_tkt,
                  "applicationId": application_id,
                  "label": 'Tickets',
                  "physicalResource": {
                    "id": resource_id_tkt,
                    "name": 'helpdesk_ticket'
                  },
                },
                "type": 'DIRECT',
                "enumerated": true,
              },
              "label": 'Item Category',
              "index": 5,
              "resourceId": resource_id_tkt,
            },
            {
              "attribute": {
                "id": tkt_attribute_obj.fetch_attribute_id('Child Tickets Count')['attributeId'],
                "label": 'Child Tickets Count',
                "dataType": 'Integer',
                "resource": {
                  "id": resource_id_tkt,
                  "applicationId": application_id,
                  "label": 'Tickets',
                  "physicalResource": {
                    "id": resource_id_tkt,
                    "name": 'helpdesk_ticket'
                  },
                },
                "type": 'DIRECT',
              },
              "label": 'Child Tickets Count',
              "index": 6,
              "resourceId": resource_id_tkt,
            }
          ]
        }
      ],
      "sortLimit": 0,
      "nestedFilter": {
        "filtersMap": {},
        "nestedFilterModule": 'DEFAULT',
        "updatable": true,
        "empty": true
      },
      "groupBy": [
        {
          "attribute": {
            "id": tkt_attribute_obj.fetch_attribute_id('Date Range')['attributeId'],
          },
        }
      ],
      "widgetSubscribes": []
    }
  end
end
