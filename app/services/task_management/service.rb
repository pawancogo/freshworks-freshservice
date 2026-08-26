# frozen_string_literal: true
# rubocop:disable Metrics/ClassLength, Cop/CopDisableFinder, Lint/RedundantCopDisableDirective
module TaskManagement
  class Service < ApplicationService # rubocop:disable Metrics/ClassLength
    attr_reader :response, :result, :action, :params

    # HTTP status codes for service responses
    SUCCESS_STATUSES = [200, 201].freeze
    CLIENT_ERROR_STATUSES = (400..499).freeze
    SERVER_ERROR_STATUSES = (500..599).freeze

    def initialize(action:, **params)
      @action = action.to_sym
      @params = params
      @response = nil
      @result = nil
    end

    def call
      validate_inputs

      begin
        @response = make_api_call
        handle_response
      rescue StandardError => e
        handle_exception(e)
      end

      self
    end

    def success?
      @result&.dig(:success) == true
    end

    def error?
      !success?
    end

    def error_message
      @result&.dig(:error_message)
    end

    def data
      @result&.dig(:data)
    end

    def status
      @result&.dig(:status) || @response&.status
    end

    def self.get_checklist(checklist_id)
      service = new(
        action: :get_checklist,
        checklist_id: checklist_id
      ).call

      return nil if service.error?

      service.data || {}
    end

    # Returns true if the checklist has all mandatory items checked, or if no checklist applies.
    # Returns false only when a checklist exists and has unchecked mandatory items.
    def self.all_mandatory_checked?(checklist_id:)
      checklist_data = get_checklist(checklist_id)
      raise ChecklistNotFoundError, "Checklist not found: #{checklist_id}" if checklist_data.nil?

      checklist_data.dig('checklist', 'all_mandatory_checked') == true
    end

    # Fetches checklist template mappings (GET). Returns response hash on success, raises on failure.
    # @return [Hash] parsed response body
    # @raise [ChecklistMappingsError] when response status is not 2xx
    def self.fetch_checklist_template_mappings(workspace_id:, checklistable_type:, checklistable_id:, include: nil)
      service = new(
        action: :fetch_checklist_template_mappings,
        workspace_id: workspace_id,
        checklistable_type: checklistable_type,
        checklistable_id: checklistable_id,
        include: include
      ).call

      raise ChecklistMappingsError, service.error_message if service.error?

      service.data || {}
    end

    private

    def validate_inputs
      case @action
      when :checklist_template_mappings
        validate_checklist_template_mappings_params
      when :fetch_checklist_template_mappings
        validate_fetch_checklist_template_mappings_params
      when :get_checklist
        validate_get_checklist_params
      end
    end

    def validate_checklist_template_mappings_params
      raise ArgumentError, 'checklist_template_mappings cannot be blank' if @params[:checklist_template_mappings].blank?
      raise ArgumentError, 'workspace_id cannot be blank' if @params[:workspace_id].blank?
    end

    def validate_fetch_checklist_template_mappings_params
      raise ArgumentError, 'workspace_id cannot be blank' if @params[:workspace_id].blank?
      raise ArgumentError, 'checklistable_type cannot be blank' if @params[:checklistable_type].blank?
      raise ArgumentError, 'checklistable_id cannot be blank' if @params[:checklistable_id].blank?
    end

    def validate_get_checklist_params
      raise ArgumentError, 'checklist_id cannot be blank' if @params[:checklist_id].blank?
    end

    def make_api_call
      case @action
      when :checklist_template_mappings
        call_checklist_template_mappings
      when :fetch_checklist_template_mappings
        call_fetch_checklist_template_mappings
      when :get_checklist
        call_get_checklist
      else
        raise ArgumentError, "Unknown action: #{@action}"
      end
    end

    def call_checklist_template_mappings
      workspace_id = @params[:workspace_id]
      checklist_template_mappings = @params[:checklist_template_mappings]

      # Build request body
      request_body = {
        checklist_template_mappings: checklist_template_mappings
      }

      # Build endpoint path
      endpoint = "task-management/ws/#{workspace_id}/checklist-template-mappings"

      # Use proxy to make the API call (proxy handles authentication and HTTP communication)
      TaskService::Proxy.call_api(
        endpoint: endpoint,
        body: request_body,
        request_method: :post,
        jwt_context: :iam
      )
    end

    def call_fetch_checklist_template_mappings
      workspace_id = @params[:workspace_id]
      endpoint = "task-management/ws/#{workspace_id}/checklist-template-mappings"
      query_params = {
        checklistable_type: @params[:checklistable_type],
        checklistable_id: @params[:checklistable_id]
      }
      query_params[:include] = @params[:include] if @params[:include].present?

      TaskService::Proxy.call_api(
        endpoint: endpoint,
        params: query_params,
        request_method: :get,
        jwt_context: :service
      )
    end

    def call_get_checklist
      checklist_id = @params[:checklist_id]
      endpoint = "task-management/checklists/#{checklist_id}"

      TaskService::Proxy.call_api(
        endpoint: endpoint,
        request_method: :get,
        jwt_context: :iam
      )
    end

    def handle_response
      case @response.status
      when *SUCCESS_STATUSES
        handle_success_response
      when *CLIENT_ERROR_STATUSES
        handle_client_error_response
      when *SERVER_ERROR_STATUSES
        handle_server_error_response
      else
        handle_unknown_status_response
      end
    end

    def handle_success_response
      parsed_body = parse_response_body
      log_success
      @result = build_success_result(parsed_body)
    end

    def handle_client_error_response
      parsed_body = parse_response_body
      error_msg = extract_error_message(parsed_body) || "Client error: #{@response.status}"
      log_error(error_msg)
      @result = build_error_result(error_msg, @response.status, parsed_body)
    end

    def handle_server_error_response
      parsed_body = parse_response_body
      error_msg = extract_error_message(parsed_body) || "Server error: #{@response.status}"
      log_error(error_msg)
      @result = build_error_result(error_msg, @response.status, parsed_body)
    end

    def handle_unknown_status_response
      error_msg = "Unknown response status: #{@response.status}"
      log_error(error_msg)
      @result = build_error_result(error_msg, @response.status)
    end

    def handle_exception(exception)
      error_msg = "Exception calling task-service: #{exception.message}"
      Rails.logger.error("#{error_msg}\n#{exception.backtrace.join("\n")}")
      @result = build_error_result(error_msg, nil, { exception: exception.class.name })
    end

    def parse_response_body
      return {} if @response.body.blank?

      # Faraday with json response middleware already parses JSON, so body might be a Hash
      if @response.body.is_a?(Hash)
        @response.body
      elsif @response.body.is_a?(String)
        JSON.parse(@response.body)
      else
        { raw_body: @response.body }
      end
    rescue JSON::ParserError => e
      Rails.logger.warn("Failed to parse response body: #{e.message}")
      { raw_body: @response.body }
    end

    def extract_error_message(parsed_body)
      return nil unless parsed_body.is_a?(Hash)

      parsed_body['error'] || parsed_body['message'] || parsed_body['errors']&.first&.dig('message')
    end

    def build_success_result(data = {})
      {
        success: true,
        status: @response.status,
        data: data,
        message: 'Task service API call successful'
      }
    end

    def build_error_result(message, status = nil, data = {})
      {
        success: false,
        status: status || @response&.status,
        error_message: message,
        data: data
      }
    end

    def log_success
      Rails.logger.info(
        "#{self.class.name} - Success: action=#{@action}, status=#{@response.status}"
      )
    end

    def log_error(message)
      Rails.logger.error(
        "#{self.class.name} - Error: action=#{@action}, status=#{@response&.status}, message=#{message}"
      )
    end
  end
end
# rubocop:enable Metrics/ClassLength, Cop/CopDisableFinder, Lint/RedundantCopDisableDirective
