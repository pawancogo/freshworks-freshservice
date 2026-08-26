# frozen_string_literal: true
module Journeys
  module ApiJourneysConstants
    TABLE_VIEW = :table
    COMPACT_VIEW = :compact
    VIEW_PREFERENCES = [TABLE_VIEW, COMPACT_VIEW]
    INDEX_FILTER_FIELDS = %w(filter_name updated_since).freeze

    ORDER_TYPE = %w(asc desc).freeze

    INDEX_FIELDS = %w(filter_name order_by order_type updated_since include query_hash only cache filter).freeze

    def default_selected_columns
      @@default_selected_columns ||= {
        display_id: 'display_id',
        subject: 'subject',
        initiator: 'requester_id',
        created_at: 'created_at',
        status: 'status',
        progress: 'progress'
      }
    end
    module_function :default_selected_columns

    def default_column_names
      @@default_column_names ||= {
        display_id: 'display_id',
        subject: 'subject',
        initiator: 'requester_id',
        created_at: 'created_at',
        status: 'status',
        progress: 'progress'
      }
    end
    module_function :default_column_names
  end
end
