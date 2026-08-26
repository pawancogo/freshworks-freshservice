# frozen_string_literal: true

class Export::DefaultReports::Widgets::HdPerfAnalysis::ResponseAccuracy
  def self.get_widget(acc_id, tkt_attribute_obj)
    resource_id_tkt = tkt_attribute_obj.fetch_resource_id('helpdesk_ticket')
    application_id = Export::CustomReports::Constants::Common::ANALYTIC_APPLICATION_ID
    {
      "existingId": 212,
      "title": 'Response Accuracy',
      "widgetType": 'REPORT',
      "type": 'CUSTOMIZED',
      "resourceId": resource_id_tkt,
      "chartType": 'line',
      "measureUnit": 'HOURS',
      "metrics": [
        {
          "source": {
            "applicationId": application_id,
            "tenantId": acc_id,
            "active": true
          },
          "applicationId": application_id,
          "function": 'COUNT',
          "reportId": 212,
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
          "sortIndex": 1,
          "nestedFilter": {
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
              }
            },
            "equation": '(1A2)',
            "nestedFilterModule": 'METRIC',
            "updatable": true,
          },
          "configs": []
        },
        {
          "source": {
            "applicationId": application_id,
            "tenantId": acc_id,
            "active": true
          },
          "applicationId": application_id,
          "function": 'COUNT',
          "reportId": 212,
          "resource": {
            "id": resource_id_tkt,
            "applicationId": application_id,
            "label": 'Tickets',
            "physicalResource": {
              "id": resource_id_tkt,
              "name": 'helpdesk_ticket'
            },
          },
          "label": 'Tickets with FCR',
          "sortIndex": 2,
          "nestedFilter": {
            # "id": 2761924,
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
                  "id": tkt_attribute_obj.fetch_attribute_id('First Contact Resolution Violated')['attributeId'],
                },
                "operator": 'IS',
                "filterValue": {
                  "type": 'SINGLE',
                  "value": 'false'
                },
              }
            },
            "equation": '(1A2A3)',
            "nestedFilterModule": 'METRIC',
            "updatable": true,
          },
          "configs": []
        },
        {
          "source": {
            "applicationId": application_id,
            "tenantId": acc_id,
            "active": true
          },
          "applicationId": application_id,
          "function": 'COUNT',
          "reportId": 212,
          "resource": {
            "id": resource_id_tkt,
            "applicationId": application_id,
            "label": 'Tickets',
            "physicalResource": {
              "id": resource_id_tkt,
              "name": 'helpdesk_ticket'
            },
          },
          "label": 'Tickets Resolved within SLA',
          "sortIndex": 3,
          "nestedFilter": {
            "filtersMap": {
              "1": {
                "attribute": {
                  "id": tkt_attribute_obj.fetch_attribute_id('Resolved Date')['attributeId'],
                },
                "operator": 'DATE_RANGE_DIMENSION',
              },
              "2": {
                "attribute": {
                  "id": tkt_attribute_obj.fetch_attribute_id('Resolution Status')['attributeId'],
                },
                "operator": 'IS',
                "filterValue": {
                  "type": 'SINGLE',
                  "value": 'Within SLA'
                },
              }
            },
            "equation": '(1A2)',
            "nestedFilterModule": 'METRIC',
            "updatable": true,
          },
          "configs": []
        },
        {
          "source": {
            "applicationId": application_id,
            "tenantId": acc_id,
            "active": true
          },
          "applicationId": application_id,
          "function": 'COUNT',
          "reportId": 212,
          "resource": {
            "id": resource_id_tkt,
            "applicationId": application_id,
            "label": 'Tickets',
            "physicalResource": {
              "id": resource_id_tkt,
              "name": 'helpdesk_ticket'
            },
          },
          "label": 'Tickets Reopened',
          "sortIndex": 4,
          "nestedFilter": {
            "filtersMap": {
              "1": {
                "attribute": {
                  "id": tkt_attribute_obj.fetch_attribute_id('Resolved Date')['attributeId'],
                },
                "operator": 'DATE_RANGE_DIMENSION',
              },
              "2": {
                "attribute": {
                  "id": tkt_attribute_obj.fetch_attribute_id('Reopen Count')['attributeId'],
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
          "configs": []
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
