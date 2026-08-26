# frozen_string_literal: true
module Itil
  class AssociationBaseValidator
    attr_accessor :items, :current_user, :item_column, :permissible_items, :item_ids
    def initialize(items:, current_user: User.current, item_column:)
      @items = items
      @current_user = current_user
      @item_column = item_column
    end

    def where_cond
      { item_column => @items }
    end

    def permitted_items
      @permissible_items ||= get_permitted_items
    end

    def valid?
      invalid_item_ids.blank?
    end

    def invalid_item_ids
      @item_ids = items - permitted_items.map(&item_column)
    end

    def get_permitted_items
      raise('get_permitted_items method not defined')
    end
  end
end
