# frozen_string_literal: true

class Export::DefaultReports::Widgets::Glance::TicketsBySource
  def self.get_widget(acc_id, tkt_attribute_obj)
    resource_id_tkt = tkt_attribute_obj.fetch_resource_id('helpdesk_ticket')
    application_id = Export::CustomReports::Constants::Common::ANALYTIC_APPLICATION_ID
    {
      "existingId": 121,
      "title": 'Tickets By Source',
      "widgetType": 'REPORT',
      "type": 'CUSTOMIZED',
      "styling": Export::DefaultReports::CommonMeta::Styling.ticket_widget_styling,
      "resourceId": resource_id_tkt,
      "chartType": 'donut',
      "metrics": [
        {
          "source": {
            "applicationId": application_id,
            "tenantId": acc_id,
            "active": true
          },
          "applicationId": application_id,
          "function": 'COUNT',
          "reportId": 121,
          "resource": {
            "id": resource_id_tkt,
            "applicationId": application_id,
            "label": 'Tickets',
            "physicalResource": {
              "id": resource_id_tkt,
              "name": 'helpdesk_ticket'
            },
          },
          "label": 'Total Tickets',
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
          "configs": ([
            {
              "attribute": {
                "id": tkt_attribute_obj.fetch_attribute_id('Source')['attributeId'],
                "label": 'Source',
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
                "association": {
                  "id": 937,
                  "resource": {
                    "id": 572,
                    "applicationId": application_id,
                    "physicalResource": {
                      "id": 640,
                      "name": 'ticket_source'
                    },
                  },
                  "name": 'account_id_source_type_id',
                },
                "type": 'LOOKUP',
                "enumerated": true,
              },
              "label": 'Source',
              "index": 1,
              "resourceId": resource_id_tkt,
              "sortType": 'asc',
              "groupByColumn": true,
              "sortColumn": true,
            }
          ] << Export::DefaultReports::CommonMeta::Attributes.glance_report_ticket_widget_attr(tkt_attribute_obj)).flatten!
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
            "id": tkt_attribute_obj.fetch_attribute_id('Source')['attributeId'],
          },
        }
      ],
      "widgetSubscribes": []
    }
  end
end
