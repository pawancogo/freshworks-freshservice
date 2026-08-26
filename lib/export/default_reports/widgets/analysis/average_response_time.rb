# frozen_string_literal: true

class Export::DefaultReports::Widgets::Analysis::AverageResponseTime
  def self.get_widget(acc_id, tkt_attribute_obj, meta, chart_type)
    resource_id_tkt = tkt_attribute_obj.fetch_resource_id('helpdesk_ticket')
    application_id = Export::CustomReports::Constants::Common::ANALYTIC_APPLICATION_ID
    widget_meta = {
      "existingId": 12354,
      "title": 'Average Response time',
      "widgetType": 'REPORT',
      "type": 'CUSTOMIZED',
      "resourceId": resource_id_tkt,
      "chartType": chart_type,
      "measureUnit": 'HOURS',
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
            "id": tkt_attribute_obj.fetch_attribute_id('Avg Response Time in Bhrs')['attributeId'],
            "label": 'Average Response Time in Bhrs',
            "dataType": 'Long',
            "measureUnit": 'HOURS',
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
          "reportId": 12354,
          "resource": {
            "id": resource_id_tkt,
            "applicationId": application_id,
            "label": 'Tickets',
            "physicalResource": {
              "id": resource_id_tkt,
              "name": 'helpdesk_ticket'
            },
          },
          "label": 'Average Response Time (in Hours)',
          "sortIndex": 1,
          "nestedFilter": {
            "id": 3060407,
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
          "configs": Export::DefaultReports::Helper::Analysis::MetaHelper.attr_config(tkt_attribute_obj, meta)
        }
      ],
      "sortLimit": 0,
      "interactiveConfig": [],
      "nestedFilter": {
        "filtersMap": {},
        "nestedFilterModule": 'DEFAULT',
        "updatable": true
      },
      "groupBy": Export::DefaultReports::Helper::Analysis::MetaHelper.group_by_config(tkt_attribute_obj, meta),
      "widgetSubscribes": []
    }
    if !meta[:include_empty]
      widget_meta[:nestedFilter][:filtersMap]['1'] = Export::DefaultReports::Helper::Analysis::MetaHelper.not_empty_filter(tkt_attribute_obj, meta)
      widget_meta[:nestedFilter][:equation] = '(1)'
    end
    if meta[:include_sort]
      widget_meta[:sortLimit] = 5
      widget_meta[:sortType] = 'TOP'
      # widget_meta[:interactiveConfig] = [
      #   {
      #     "eqIndex": 0,
      #     "type": 'rankOrder',
      #     "sortIndex": 1
      #   }
      # ]
    end
    return widget_meta
  end
end
