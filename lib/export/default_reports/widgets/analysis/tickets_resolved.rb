# frozen_string_literal: true

class Export::DefaultReports::Widgets::Analysis::TicketsResolved
  def self.get_widget(acc_id, tkt_attribute_obj, meta, chart_type)
    resource_id_tkt = tkt_attribute_obj.fetch_resource_id('helpdesk_ticket')
    application_id = Export::CustomReports::Constants::Common::ANALYTIC_APPLICATION_ID
    widget_meta = {
      "existingId": 12350,
      "title": 'Tickets Resolved',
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
          "reportId": 12350,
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
          "configs": Export::DefaultReports::Helper::Analysis::MetaHelper.attr_config(tkt_attribute_obj, meta)
        }
      ],
      "sortLimit": 0,
      "interactiveConfig": [],
      "nestedFilter": {
        "filtersMap": {},
        "nestedFilterModule": 'DEFAULT',
        "updatable": true,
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
