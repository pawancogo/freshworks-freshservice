# frozen_string_literal: true

module Asset
  module Channel
    module Device42
      class MainApplianceController < Asset::ApplicationController
        include CommonConcern
        include ::UtilityConcerns::StrongParameters

        before_action :load_object, :build_object
        before_action :validate_params, only: :register

        def register
          begin
            @d42_config.new_record? ? insert : update
          rescue => e
            Rails.logger.error("Error occurred while saving Device42 configuration, exception_message=#{e.message}, backtrace=#{e.backtrace.first(10)}")
            render_errors({})
          end
        end

        private

        def feature_name
          FeatureConstants::CMDB
        end

        def validate_params
          validation = Asset::MainApplianceValidation.new(params)
          render_errors(validation.errors) unless validation.valid?
        end

        def allowed_permit_action?
          [:register].include?(action_name.to_sym)
        end

        def accessible_permit_keys
          [configuration: [:device42_endpoint, discovery_jobs: {}]]
        end

        def scoper
          account.configs.find_by(config_type: Config::TYPES[:device42_discovery])
        end

        def load_object
          @d42_config = scoper
        end

        def build_object
          if @d42_config.present?
            @d42_config.config.merge!(permit_params[:configuration])
          else
            @d42_config = account.configs.new({ config: permit_params[:configuration], config_type: Config::TYPES[:device42_discovery] })
          end
        end

        def insert
          @d42_config.save! # Insert record
          render_data('success', status: 201)
        end

        def update
          @d42_config.save! # Update record
          render_data('success', status: 200)
        end
      end
    end
  end
end
