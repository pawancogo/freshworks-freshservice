# frozen_string_literal: true

class Export::DefaultReports::Widgets::Analysis::TicketsSubmitted
  def self.get_widget(acc_id, tkt_attribute_obj, meta, chart_type)
    resource_id_tkt = tkt_attribute_obj.fetch_resource_id('helpdesk_ticket')
    application_id = Export::CustomReports::Constants::Common::ANALYTIC_APPLICATION_ID
    widget_meta = {
      "existingId": 12357,
      "title": 'Tickets Submitted',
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
          "function": 'COUNT',
          "reportId": 12357,
          "resource": {
            "id": resource_id_tkt,
            "applicationId": application_id,
            "label": 'Tickets',
            "physicalResource": {
              "id": resource_id_tkt,
              "name": 'helpdesk_ticket'
            },
          },
          "label": 'Submitted Tickets',
          "sortIndex": 1,
          "nestedFilter": {
            "filtersMap": {
              "1": {
                "attribute": {
                  "id": tkt_attribute_obj.fetch_attribute_id('Assigned Date')['attributeId'],
                },
                "operator": 'DATE_RANGE_DIMENSION'
              }
            },
            "equation": '(1)',
            "nestedFilterModule": 'METRIC',
            "updatable": true
          },
          "configs": []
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
