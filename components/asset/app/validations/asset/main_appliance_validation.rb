# frozen_string_literal: true

module Asset
  class MainApplianceValidation < ApiValidation
    validate :validate_params

    def validate_params
      @errors = {}
      if valid_request?
        validate_endpoints
        validate_discovery_endpoints
      else
        Rails.logger.info("message=invalid request object, errors=#{@errors}")
      end
      @errors
    end

    def valid_request?
      if @main_appliance.blank?
        @errors[:request_object] = 'request object is missing or empty'
        is_valid = false
      elsif !@main_appliance.key?(:configuration)
        @errors[:configuration] = "'configuration' key is missing"
        is_valid = false
      elsif @main_appliance.dig(:configuration).blank?
        @errors[:configuration] = "'configuration' value is empty"
        is_valid = false
      elsif !valid_hash?(@main_appliance.dig(:configuration))
        @errors[:configuration] = "'configuration' is not a hash"
        is_valid = false
      else
        is_valid = true
      end
      is_valid
    end

    def valid_hash?(value)
      value.is_a?(Hash) || (value.is_a?(ActionController::Parameters) && value.to_h.is_a?(Hash))
    end

    def validate_endpoints
      # Check if device42_endpoint is present and not empty
      if @configuration[:device42_endpoint].to_s.strip.empty?
        @errors[:device42_endpoint] = "'device42_endpoint' is missing or empty"
      end
    end

    def validate_discovery_endpoints
      # Check if discovery_jobs is a hash and validate its keys
      discovery_jobs = @configuration[:discovery_jobs]
      if discovery_jobs.blank? || !discovery_jobs.to_h.is_a?(Hash)
        @errors[:discovery_jobs] = "'discovery_jobs' is missing or empty"
      else
        discovery_jobs.each do |key, value|
          @errors[key] = "'#{key}' in 'discovery_jobs' is empty" if value.to_s.strip.empty?
        end
      end
    end
  end
end
