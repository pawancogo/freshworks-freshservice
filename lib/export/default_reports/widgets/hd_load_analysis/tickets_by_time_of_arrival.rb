# frozen_string_literal: true

class Export::DefaultReports::Widgets::HdLoadAnalysis::TicketsByTimeOfArrival
  def self.get_widget(acc_id, tkt_attribute_obj)
    resource_id_tkt = tkt_attribute_obj.fetch_resource_id('helpdesk_ticket')
    application_id = Export::CustomReports::Constants::Common::ANALYTIC_APPLICATION_ID
    {
      "existingId": 213,
      "title": 'Tickets By Time of Arrival',
      "widgetType": 'REPORT',
      "type": 'CUSTOMIZED',
      "resourceId": resource_id_tkt,
      "chartType": 'grouped_bar',
      "measureUnit": 'HOURS',
      "metrics": [
        {
          "source": {
            "applicationId": application_id,
            "lastModifiedDate": 1618345086,
            "tenantId": acc_id,
            "active": true
          },
          "applicationId": application_id,
          "function": 'COUNT',
          "reportId": 213,
          "resource": {
            "id": resource_id_tkt,
            "applicationId": application_id,
            "label": 'Tickets',
            "physicalResource": {
              "id": resource_id_tkt,
              "name": 'helpdesk_ticket'
            },
          },
          "label": 'Tickets Received',
          "sortIndex": 1,
          "nestedFilter": {
            "filtersMap": {
              "1": {
                "attribute": {
                  "id": tkt_attribute_obj.fetch_attribute_id('Created Date')['attributeId'],
                },
                "operator": 'DATE_RANGE_DIMENSION',
              },
              "2": {
                "attribute": {
                  "id": tkt_attribute_obj.fetch_attribute_id('Created Date')['attributeId'],
                },
                "operator": 'IN_THE_LAST',
                "filterValue": {
                  "type": 'TIMEDURATION',
                  "value": 30,
                  "unit": 'DAYS'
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
                "id": tkt_attribute_obj.fetch_attribute_id('Created Date')['attributeId'],
                "label": 'Created Date',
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
              "label": 'Created Date',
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
          "reportId": 213,
          "resource": {
            "id": resource_id_tkt,
            "applicationId": application_id,
            "label": 'Tickets',
            "physicalResource": {
              "id": resource_id_tkt,
              "name": 'helpdesk_ticket'
            },
          },
          "label": 'Tickets Resolved',
          "sortIndex": 2,
          "nestedFilter": {
            # "id": 2761788,
            "filtersMap": {
              "1": {
                "attribute": {
                  "id": tkt_attribute_obj.fetch_attribute_id('Resolved Date')['attributeId'],
                },
                "operator": 'DATE_RANGE_DIMENSION',
              },
              "2": {
                "attribute": {
                  "id": tkt_attribute_obj.fetch_attribute_id('Status')['attributeId'],
                },
                "operator": 'INCLUDES',
                "filterValue": {
                  "type": 'LIST',
                  "value": %w[Resolved Closed],
                },
              },
              "3": {
                "attribute": {
                  "id": tkt_attribute_obj.fetch_attribute_id('Resolved Date')['attributeId'],
                },
                "operator": 'IN_THE_LAST',
                "filterValue": {
                  "type": 'TIMEDURATION',
                  "value": 30,
                  "unit": 'DAYS'
                },
              }
            },
            "equation": '(1A2A3)',
            "nestedFilterModule": 'METRIC',
            "updatable": true,
          },
          "configs": [
            {
              "attribute": {
                "id": tkt_attribute_obj.fetch_attribute_id('Created Date')['attributeId'],
                "label": 'Created Date',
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
              "label": 'Created Date',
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
        # "id": 2761786,
        "filtersMap": {},
        "nestedFilterModule": 'DEFAULT',
        "updatable": true,
        "empty": true
      },
      "groupBy": [
        {
          "attribute": {
            "id": tkt_attribute_obj.fetch_attribute_id('Date Range')['attributeId'],
            "label": 'Hour of the day'
          },
          "unit": 'HOUR_OF_THE_DAY'
        }
      ],
      "widgetSubscribes": []
    }
  end
end
