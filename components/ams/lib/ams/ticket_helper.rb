# frozen_string_literal: true

module Ams
  module TicketHelper
    def ticket_actions
      %w(group_id department_id status impact urgency priority)
    end

    def serialize_associated_actions(result)
      result['group'] = fetch_group_id_data(result.delete('group_id'))
      result['department'] = fetch_department_id_data(result.delete('department_id'))
    end

    def fetch_group_id_data(id)
      serialize_data(id, Account.current.groups_from_cache.detect { |x| id == x.id }&.name)
    end

    def fetch_department_id_data(id)
      serialize_data(id, Account.current.departments.where(id: id).pluck(:name).first)
    end

    def fetch_status_data(id)
      Helpdesk::TicketStatus.status_objects_from_cache(Account.current).detect { |x| id == x.status_id }&.name
    end

    def fetch_impact_data(id)
      TicketConstants::IMPACT_NAMES_BY_KEY[id]
    end

    def fetch_urgency_data(id)
      TicketConstants::URGENCY_NAMES_BY_KEY[id]
    end

    def fetch_priority_data(id)
      TicketConstants::PRIORITY_NAMES_BY_KEY[id]
    end

    def fetch_category_data(category_hash)
      category_hash[:category] = fetch_category(category_hash[:category])
      category_hash[:sub_category] = fetch_sub_category(category_hash[:sub_category])
      category_hash[:item_category] = fetch_item_category(category_hash[:item_category])
      category_hash
    end

    def fetch_category(value)
      @category ||= Account.current.shared_picklist_value_from_cache.detect { |x| value == x[:value] }
      @category && @category[:value]
    end

    def fetch_sub_category(value)
      return nil if value.nil? || @category.nil?
      @sub_category ||= @category[:nested_options]&.detect { |x| value == x[:value] }
      @sub_category && @sub_category[:value]
    end

    def fetch_item_category(value)
      return nil if value.nil? || @sub_category.nil?
      @item_category ||= @sub_category[:nested_options]&.detect { |x| value == x[:value] }
      @item_category && @item_category[:value]
    end

    def serialize_data(id, value)
      value.nil? ? nil : { id: id, value: value }
    end
  end
end
