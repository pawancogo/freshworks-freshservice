# frozen_string_literal: true

module ListView
  module Framework
    # Generic blueprint for filter responses
    # Works with both default and custom filters from the ListView framework
    class FilterBlueprint < ApplicationBlueprint
      # Basic view - just ID and name
      view :basic do
        field :id
        field :name do |obj|
          CGI.unescapeHTML(obj[:name] || obj['name'] || '')
        end
      end

      # List view - for index action
      view :list do
        include_view :basic
        field :default
        field :user_id
        field :is_starred
        field :editable
        field :deletable
      end

      # Detail view - for show/create/update actions
      view :detail do
        include_view :list
        field :query_hash
        field :order_by
        field :order_type
        field :per_page
        field :created_at
        field :updated_at
      end

      # Default implementation works with Hash objects
      # Override methods if needed for ActiveRecord objects

      def self.prepare(obj)
        # Ensure we're working with a hash with string keys
        obj.is_a?(Hash) ? obj.with_indifferent_access : obj
      end
    end
  end
end
