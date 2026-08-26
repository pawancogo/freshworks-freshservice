# frozen_string_literal: true
module Freshchat
  class AppIdValidator
    attr_reader :domain

    def initialize(params:)
      @params = params
      @domain = ''
    end

    def call
      validate_in_region(current_region) || validate_app_id_across_all_region
    end

    private

    def all_region
      FreshchatConfig.with_indifferent_access[:domain_url].keys
    end

    def current_region
      @_current_region ||= PodConfig['CURRENT_POD']
    end

    def validator(region)
      Freshchat::Validator.new(params: @params.merge({region: region}))
    end

    def validate_app_id_across_all_region
      (all_region - [current_region]).any? do |region|
        validate_in_region(region)
      end
    end

    def validate_in_region(region_name)
      Rails.logger.info "Validating app Id for region: #{region_name}"
      @domain = validator(region_name).call
      @domain.present?
    end
  end
end
