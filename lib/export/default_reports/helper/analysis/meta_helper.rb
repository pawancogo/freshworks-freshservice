# frozen_string_literal: true

class Export::DefaultReports::Helper::Analysis::MetaHelper
  def self.attr_config(tkt_attribute_obj, meta)
    resource_id_tkt = tkt_attribute_obj.fetch_resource_id('helpdesk_ticket')
    [
      {
        "association": {
          "1": {
            "id": tkt_attribute_obj.fetch_attribute_id(meta[:attribute])['association_id'],
          }
        },
        "attribute": {
          "id": tkt_attribute_obj.fetch_attribute_id(meta[:attribute])['attributeId'],
          "label": 'Name',
          "dataType": 'String',
          "resource": {
            "id": tkt_attribute_obj.fetch_resource_id(meta[:resource_table]),
            "applicationId": 1,
            "label": meta[:resource_label],
            "physicalResource": {
              "id": tkt_attribute_obj.fetch_resource_id(meta[:resource_table]),
              "name": meta[:resource_table]
            },
          },
          "type": 'DIRECT',
          "dynamicFiltersSupported": ['ME'],
          "searchEnabled": true,
        },
        "label": 'Name',
        "index": 1,
        "resourceId": resource_id_tkt,
        "sortType": 'asc',
        "groupByColumn": true,
        "sortColumn": true,
      },
      {
        "attribute": {
          "id": tkt_attribute_obj.fetch_attribute_id('Last Updated Date')['attributeId'],
          "label": 'Last Updated Date',
          "dataType": 'Timestamp',
          "resource": {
            "id": resource_id_tkt,
            "applicationId": 1,
            "label": 'Tickets',
            "physicalResource": {
              "id": resource_id_tkt,
              "name": 'helpdesk_ticket'
            },
          },
          "type": 'DIRECT',
        },
        "label": 'Last Updated Date',
        "index": 2,
        "resourceId": resource_id_tkt,
      },
      {
        "attribute": {
          "id": tkt_attribute_obj.fetch_attribute_id('Urgency')['attributeId'],
          "label": 'Urgency',
          "dataType": 'String',
          "resource": {
            "id": resource_id_tkt,
            "applicationId": 1,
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
        "index": 3,
        "resourceId": resource_id_tkt,
      },
      {
        "attribute": {
          "id": tkt_attribute_obj.fetch_attribute_id('First Response Date')['attributeId'],
          "label": 'First Response Date',
          "dataType": 'Timestamp',
          "resource": {
            "id": resource_id_tkt,
            "applicationId": 1,
            "label": 'Tickets',
            "physicalResource": {
              "id": resource_id_tkt,
              "name": 'helpdesk_ticket'
            },
          },
          "type": 'DIRECT',
        },
        "label": 'First Response Date',
        "index": 4,
        "resourceId": resource_id_tkt,
      },
      {
        "attribute": {
          "id": tkt_attribute_obj.fetch_attribute_id('Item Category')['attributeId'],
          "label": 'Item Category',
          "dataType": 'String',
          "resource": {
            "id": resource_id_tkt,
            "applicationId": 1,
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
        "index": 5,
        "resourceId": resource_id_tkt,
      },
      {
        "attribute": {
          "id": tkt_attribute_obj.fetch_attribute_id('Child Tickets Count')['attributeId'],
          "label": 'Child Tickets Count',
          "dataType": 'Integer',
          "resource": {
            "id": resource_id_tkt,
            "applicationId": 1,
            "label": 'Tickets',
            "physicalResource": {
              "id": resource_id_tkt,
              "name": 'helpdesk_ticket'
            },
          },
          "type": 'DIRECT',
        },
        "label": 'Child Tickets Count',
        "index": 6,
        "resourceId": resource_id_tkt,
      }
    ]
  end

  def self.group_by_config(tkt_attribute_obj, meta)
    [
      {
        "attribute": {
          "id": tkt_attribute_obj.fetch_attribute_id(meta[:attribute])['attributeId'],
        },
        "association": {
          "1": {
            "id": tkt_attribute_obj.fetch_attribute_id(meta[:attribute])['association_id'],
          }
        }
      }
    ]
  end

  def self.not_empty_filter(tkt_attribute_obj, meta)
    {
      "attribute": {
        "id": tkt_attribute_obj.fetch_attribute_id(meta[:attribute])['attributeId'],
      },
      "association": {
        "1": {
          "id": tkt_attribute_obj.fetch_attribute_id(meta[:attribute])['association_id'],
        }
      },
      "operator": 'IS_NOT_EMPTY',
    }
  end
end
