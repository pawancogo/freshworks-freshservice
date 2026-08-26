# frozen_string_literal: true

class Export::DefaultReports::Widgets::Analysis::AvgCustomerInteractions
  def self.get_widget(acc_id, tkt_attribute_obj, meta, chart_type)
    resource_id_tkt = tkt_attribute_obj.fetch_resource_id('helpdesk_ticket')
    application_id = Export::CustomReports::Constants::Common::ANALYTIC_APPLICATION_ID
    widget_meta = {
      "existingId": 12356,
      "title": 'Average Customer Interactions',
      "widgetType": 'REPORT',
      "type": 'CUSTOMIZED',
      "resourceId": resource_id_tkt,
      "chartType": chart_type,
      "metrics": [
        {
          "source": {
            "applicationId": application_id,
            "tenantId": acc_id,
            "active": true
          },
          "applicationId": application_id,
          "function": 'AVG',
          "selectColumn": {
            "id": tkt_attribute_obj.fetch_attribute_id('Customer Reply Count')['attributeId'],
            "label": 'Customer Reply Count',
            "dataType": 'Integer',
            "attributeTypeValue": 15,
            "resource": {
              "id": resource_id_tkt,
              "applicationId": application_id,
              "label": 'Tickets',
              "physicalResource": {
                "id": resource_id_tkt,
                "name": 'helpdesk_ticket'
              }
            },
            "type": 'DIRECT'
          },
          "reportId": 12356,
          "resource": {
            "id": resource_id_tkt,
            "applicationId": application_id,
            "label": 'Tickets',
            "physicalResource": {
              "id": resource_id_tkt,
              "name": 'helpdesk_ticket'
            }
          },
          "label": 'Average Customer Interactions',
          "sortIndex": 1,
          "nestedFilter": {
            "filtersMap": {
              "1": {
                "attribute": {
                  "id": tkt_attribute_obj.fetch_attribute_id('Resolved Date')['attributeId']
                },
                "operator": 'DATE_RANGE_DIMENSION'
              }
            },
            "equation": '(1)',
            "nestedFilterModule": 'METRIC',
            "updatable": true,
          },
          "configs": Export::DefaultReports::Helper::Analysis::MetaHelper.attr_config(tkt_attribute_obj, meta)
        }
      ],
      "sortLimit": 5,
      "sortType": 'TOP',
      "interactiveConfig": [],
      # "interactiveConfig": [
      #   {
      #     "type": "rankOrder",
      #     "eqIndex": 0,
      #     "sortIndex": 1
      #   }
      # ],
      "nestedFilter": {
        "filtersMap": {
          "1": {
            "attribute": {
              "id": tkt_attribute_obj.fetch_attribute_id(meta[:attribute])['attributeId'],
            },
            "association": {
              "1": {
                "id": tkt_attribute_obj.fetch_attribute_id(meta[:attribute])['association_id'],
              }
            },
            "operator": 'IS_NOT_EMPTY'
          }
        },
        "equation": '(1)',
        "nestedFilterModule": 'REPORT',
        "updatable": true,
        "empty": false
      },
      "groupBy": Export::DefaultReports::Helper::Analysis::MetaHelper.group_by_config(tkt_attribute_obj, meta),
      "widgetSubscribes": []
    }
    return widget_meta
  end
end
