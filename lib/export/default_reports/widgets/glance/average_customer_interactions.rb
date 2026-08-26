# frozen_string_literal: true

class Export::DefaultReports::Widgets::Glance::AverageCustomerInteractions
  def self.get_widget(acc_id, tkt_attribute_obj)
    resource_id_tkt = tkt_attribute_obj.fetch_resource_id('helpdesk_ticket')
    application_id = Export::CustomReports::Constants::Common::ANALYTIC_APPLICATION_ID
    {
      "existingId": 118,
      "title": 'Average Customer Interactions',
      "widgetType": 'REPORT',
      "type": 'CUSTOMIZED',
      "styling": Export::DefaultReports::CommonMeta::Styling.glance_small_widget_style,
      "resourceId": resource_id_tkt,
      "chartType": 'text',
      "measureUnit": 'HOURS',
      "metrics": [
        {
          "source": {
            "applicationId": application_id,
            "tenantId":  acc_id,
            "active": true
          },
          "applicationId": application_id,
          "function": 'AVG',
          "selectColumn": {
            "id": tkt_attribute_obj.fetch_attribute_id('Customer Reply Count')['attributeId'],
            "label": 'Customer Reply Count',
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
          "reportId": 118,
          "resource": {
            "id": resource_id_tkt,
            "applicationId": application_id,
            "label": 'Tickets',
            "physicalResource": {
              "id": resource_id_tkt,
              "name": 'helpdesk_ticket'
            },
          },
          "label": 'Average Customer Interactions',
          "sortIndex": 1,
          "nestedFilter": {
            "filtersMap": {
              "1": {
                "attribute": {
                  "id":tkt_attribute_obj.fetch_attribute_id('Resolved Date')['attributeId'],
                },
                "operator": 'DATE_RANGE_DIMENSION',
              }
            },
            "equation": '(1)',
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
      "groupBy": [],
      "widgetSubscribes": []
    }
  end
end
