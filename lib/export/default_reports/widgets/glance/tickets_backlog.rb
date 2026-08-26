# frozen_string_literal: true

class Export::DefaultReports::Widgets::Glance::TicketsBacklog
  def self.get_widget(acc_id, tkt_attribute_obj)
    resource_id_tkt = tkt_attribute_obj.fetch_resource_id('helpdesk_ticket')
    application_id = Export::CustomReports::Constants::Common::ANALYTIC_APPLICATION_ID
    widget_meta = {
      "existingId": 119,
      "title": 'Backlog Tickets',
      "widgetType": 'REPORT',
      "type": 'CUSTOMIZED',
      "styling": Export::DefaultReports::CommonMeta::Styling.glance_small_widget_style,
      "resourceId": resource_id_tkt,
      "chartType": 'text',
      "metrics": [
        {
          "source": {
            "applicationId": application_id,
            "tenantId":  acc_id,
            "active": true
          },
          "applicationId": application_id,
          "function": 'COUNT',
          "reportId": 119,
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
          "sortIndex": 1,
          "nestedFilter": {
            "nestedFilterModule": 'METRIC',
            "updatable": true,
          },
          "configs": [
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
              "index": 1,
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
              "index": 2,
              "resourceId": resource_id_tkt,
            },
            {
              "attribute": {
                "id":  tkt_attribute_obj.fetch_attribute_id('First Response Date')['attributeId'],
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
              "index": 3,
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
              "index": 4,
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
              "index": 5,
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
      "groupBy": [],
      "widgetSubscribes": []
    }
    widget_meta[:metrics][0][:selectColumn] = Export::DefaultReports::CommonMeta::Attributes.backlog_tickets_select_column(tkt_attribute_obj, resource_id_tkt, application_id)
    widget_meta[:metrics][0][:nestedFilter][:filtersMap] = {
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
    widget_meta[:metrics][0][:nestedFilter][:equation] = '(1A2)'
    return widget_meta
  end
end
