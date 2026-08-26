# frozen_string_literal: true

class Export::DefaultReports::CommonMeta::Attributes
  def self.glance_report_ticket_widget_attr(tkt_attribute_obj)
    resource_id_tkt = tkt_attribute_obj.fetch_resource_id('helpdesk_ticket')
    attr_list = []
    attr_list << get_last_updated_date(tkt_attribute_obj, resource_id_tkt)
    attr_list << get_urgency(tkt_attribute_obj, resource_id_tkt)
    attr_list << get_first_response_date(tkt_attribute_obj, resource_id_tkt)
    attr_list << get_item_category(tkt_attribute_obj, resource_id_tkt)
    attr_list << get_child_ticket_count_attrib(tkt_attribute_obj, resource_id_tkt)
    attr_list
  end

  def self.backlog_tickets_select_column(tkt_attribute_obj, resource_id_tkt, application_id)
    {
      "id": tkt_attribute_obj.fetch_attribute_id('Unresolved Tickets')['attributeId'],
      "label": 'Unresolved Tickets',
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
    }
  end

  private

  def self.get_last_updated_date(tkt_attribute_obj, resource_id_tkt)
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
      "resourceId": resource_id_tkt
    }
  end

  def self.get_urgency(tkt_attribute_obj, resource_id_tkt)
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
    }
  end

  def self.get_first_response_date(tkt_attribute_obj, resource_id_tkt)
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
    }
  end

  def self.get_item_category(tkt_attribute_obj, resource_id_tkt)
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
    }
  end

  def self.get_child_ticket_count_attrib(tkt_attribute_obj, resource_id_tkt)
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
  end
end
