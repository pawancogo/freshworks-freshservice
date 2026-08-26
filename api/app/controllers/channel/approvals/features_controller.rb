# frozen_string_literal: true

module Channel
  module Approvals
    class FeaturesController < ApiApplicationController
      include Channel::Internal::InternalServicesConcern
      include SanitizeSerializeValues
      skip_before_action :load_object, :after_load_object, only: [:index]
      before_action :validate_filter_params, only: [:index]

      def index
        @response_data = { features: [] }
        @response_data[:features] = features_to_filter.each_with_object([]) do |feat, arr|
          flag_hash = {
            flag_name: feat,
            presence: Account.current.account_additional_settings_from_cache.flags[feat] || Account.current.feature_from_cache[feat.to_sym] || false
          }
          arr << flag_hash
        end
        @response_data[:features] << { flag_name: 'itil_modules_data_drop', presence: BaseRedis.sorted_key_exists(Itil::RedisKeys::ITIL_MODULES_DATA_DROP, Account.current.id) }
        render '/response'
      end

      private

      def features_to_filter
        sanitize_value(params[:name].to_s.split(','))
      end

      def validate_filter_params(additional_fields = [:name])
        super(additional_fields)
      end
    end
  end
end
