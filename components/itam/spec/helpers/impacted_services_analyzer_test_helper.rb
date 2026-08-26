# frozen_string_literal: true
module Itam
  module ImpactedServicesAnalyzerTestHelper
    HEALTH_STATUSES = %w(Impacted Operational)

    def build_impacts_response(ids, generate_empty = false)
      {
        'meta' => {
          'page' => 1,
          'total_count' => 30,
          'per_page' => 30
        },
        'associations' => generate_empty ? [] : ids.map do |id|
          {
            'type' => 'businessapp',
            'id' => id.to_s,
            'name' => "asset_#{id}",
            'level' => 1,
            'health_status' => HEALTH_STATUSES.sample
          }
        end
      }.with_indifferent_access
    end

    def build_business_service_response(ids)
      {
        businessapps: ids.map { |id| { businessapp_id: id, name: "asset_#{id}" } }
      }.with_indifferent_access
    end

    def build_error_response
      { 'errors' => [
        {
          category: 'ci',
          id: 1,
          code: 'invalid_value',
          msg: "CI with this id doesn't exist"
        }
      ] }
    end

    def generate_ci_ids(count)
      # Unique ids required: device42_cmdb_requests has a unique index on
      # (account_id, requestable_type, requestable_id, item_type, item_id).
      # Independent Faker draws can repeat and make Itam::Cmdb::Request.import fail.
      raise ArgumentError, 'generate_ci_ids: count must be <= 900' if count > 900

      (100..999).to_a.sample(count)
    end
  end
end
