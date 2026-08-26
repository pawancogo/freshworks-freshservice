# frozen_string_literal: true
module Asset
  module AssetCandidateConstants
    extend self

    def field_mappings
      @@field_mappings ||= { service_id: :asset_id }.freeze
    end

    def index_fields
      @@index_fields ||= %w(trashed only).freeze
    end

    def permissible_filter_params
      @@permissible_filter_params ||= (ApiConstants::DEFAULT_INDEX_FIELDS + index_fields).freeze
    end
  end
end
