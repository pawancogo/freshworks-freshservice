# frozen_string_literal: true

class Export::DefaultReports::Widgets::HdLoadAnalysis::TicketsStatusComparison
  def self.get_widget(acc_id, tkt_attribute_obj)
    resource_id_tkt = tkt_attribute_obj.fetch_resource_id('helpdesk_ticket')
    application_id = Export::CustomReports::Constants::Common::ANALYTIC_APPLICATION_ID
    widget_meta = {
      "existingId": 212,
      "title": 'Tickets Received vs Resolved vs Backlog',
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
          "label": 'Received tickets',
          "sortIndex": 1,
          "nestedFilter": {
            "filtersMap": {
              "1": {
                "attribute": {
                  "id": tkt_attribute_obj.fetch_attribute_id('Created Date')['attributeId'],
                },
                "operator": 'DATE_RANGE_DIMENSION',
              }
            },
            "equation": '(1)',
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
          "label": 'Resolved Tickets',
          "sortIndex": 2,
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
          "label": 'Backlog Tickets',
          "sortIndex": 3,
          "nestedFilter": {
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
    widget_meta[:metrics][2][:selectColumn] = Export::DefaultReports::CommonMeta::Attributes.backlog_tickets_select_column(tkt_attribute_obj, resource_id_tkt, application_id)
    widget_meta[:metrics][2][:nestedFilter][:filtersMap] = {
      "1": {
        "attribute": {
          "id": tkt_attribute_obj.fetch_attribute_id('Time Period')['attributeId'],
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
          "id": tkt_attribute_obj.fetch_attribute_id('Time Period')['attributeId'],
        },
        "operator": 'DATE_RANGE_DIMENSION',
      }
    }
    widget_meta[:metrics][2][:nestedFilter][:equation] = '(1A2)'
    return widget_meta
  end
end
