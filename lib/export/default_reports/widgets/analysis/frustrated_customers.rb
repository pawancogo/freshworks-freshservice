# frozen_string_literal: true

class Export::DefaultReports::Widgets::Analysis::FrustratedCustomers
  def self.get_widget(acc_id, tkt_attribute_obj, meta, chart_type)
    resource_id_tkt = tkt_attribute_obj.fetch_resource_id('helpdesk_ticket')
    application_id = Export::CustomReports::Constants::Common::ANALYTIC_APPLICATION_ID
    widget_meta = {
      "existingId": 12358,
      "title": 'Frustrated Customers',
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
          "function": 'PERCENTAGE',
          "reportId": 12358,
          "resource": {
            "id": resource_id_tkt,
            "applicationId": application_id,
            "label": 'Tickets',
            "physicalResource": {
              "id": resource_id_tkt,
              "name": 'helpdesk_ticket'
            }
          },
          "label": 'Percentage Tickets',
          "sortIndex": 1,
          "nestedFilter": {
            "filtersMap": {
              "1": {
                "attribute": {
                  "id": tkt_attribute_obj.fetch_attribute_id('Resolved Date')['attributeId'],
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
          },
          "2": {
            "attribute": {
              "id": tkt_attribute_obj.fetch_attribute_id('survey_name')['attributeId'],
            },
            "association": {
              "1": {
                "id": tkt_attribute_obj.fetch_attribute_id('survey_name')['association_id']
              }
            },
            "operator": 'IS_NOT_EMPTY'
          },
          "3": {
            "attribute": {
              "id": tkt_attribute_obj.fetch_attribute_id('survey_result')['attributeId']
            },
            "association": {
              "1": {
                "id": tkt_attribute_obj.fetch_attribute_id('survey_result')['association_id']
              }
            },
            "operator": 'IS',
            "filterValue": {
              "type": 'SINGLE',
              "value": 'unhappy'
            }
          }
        },
        "equation": '(1A2A3)',
        "nestedFilterModule": 'REPORT',
        "updatable": true,
      },
      "groupBy": Export::DefaultReports::Helper::Analysis::MetaHelper.group_by_config(tkt_attribute_obj, meta),
      "widgetSubscribes": []
    }
    return widget_meta
  end
end
