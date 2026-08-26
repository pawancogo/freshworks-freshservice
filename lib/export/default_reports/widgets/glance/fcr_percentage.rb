# frozen_string_literal: true

class Export::DefaultReports::Widgets::Glance::FcrPercentage
  def self.get_widget(acc_id, tkt_attribute_obj)
    resource_id_tkt = tkt_attribute_obj.fetch_resource_id('helpdesk_ticket')
    application_id = Export::CustomReports::Constants::Common::ANALYTIC_APPLICATION_ID
    {
      "existingId": 122,
      "title": 'FCR %',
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
          "function": 'PERCENTAGE',
          "selectColumn": {
            "id": tkt_attribute_obj.fetch_attribute_id('Received Tickets')['attributeId'],
            "label": 'Received Tickets',
            "dataType": 'Integer',
            "attributeTypeValue": 8,
            "resource": {
              "id": resource_id_tkt,
              "applicationId": application_id,
              "label": 'Tickets',
              "physicalResource": {
                "id": resource_id_tkt,
                "name": 'helpdesk_ticket'
              },
            },
            "type": 'DERIVED'
          },
          "reportId": 122,
          "resource": {
            "id": resource_id_tkt,
            "applicationId": application_id,
            "label": 'Tickets',
            "physicalResource": {
              "id": resource_id_tkt,
              "name": 'helpdesk_ticket'
            },
          },
          "label": 'FCR %',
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
                  "id": tkt_attribute_obj.fetch_attribute_id('First Contact Resolution Violated')['attributeId'],
                },
                "operator": 'IS',
                "filterValue": {
                  "type": 'SINGLE',
                  "value": 'false'
                }
              }
            },
            "equation": '(1A2)',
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
        "filtersMap": {
          "1": {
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
        "equation": '(1)',
        "nestedFilterModule": 'REPORT',
        "updatable": true,
      },
      "groupBy": [],
      "widgetSubscribes": []
    }
  end
end
