# frozen_string_literal: true

module TimeTracking
  module RenderConcern
    def respond_with_tt_service?
      Account.current.advanced_time_tracking?
    end

    def render_tt_response(data = {})
      return if performed? # If incase error is handled in request_error
      @response_data = data
      render '/response'
    end

    def handle_tt_errors(&block)
      yield
    rescue Circuitbox::ServiceFailureError, Circuitbox::OpenCircuitError => err
      Rails.logger.error("Error: time_tracking API call: account_id: #{Account.current.id}, error: #{err.message}")
      render_request_error(:unknown_error, 503)
    rescue RestClient::Exception => err
      Rails.logger.error("Error: time_tracking API call: account_id: #{Account.current.id}, error: #{err.message}")
      request_error(err, params)
    end

    def request_error(exception, params)
      case exception.http_code
        when 400
          error_response = JSON.parse(exception.response.to_s) rescue nil
          render_errors([]) and return unless error_response

          errors = error_response.fetch('errors', []).to_h do |error|
            [error.dig('field'), (error.dig('defaultMessage') or error.dig('message'))]
          end

          # As the form fields UI is in legacy, error format expected in FE varies.
          # Thus we have different error response formats.
          if params[:controller].eql?('time_sheet_fields')
            error_msg = {}
            error_msg[:error_msg] = errors&.values
            render_service_errors(error_msg, 400)
          else
            render_errors(errors)
          end
        when 401, 403
          access_denied
        when 404
          render_base_error(:invalid_id, 404, id: params[:id].to_i)
        when 422
          render_base_error(:unprocessable_entity, 422)
        else
          render_errors([])
      end
    end

    def agent_additional_fields(user = User.current)
      reporting_manager_id = user.reporting_manager_id
      if reporting_manager_id
        current_delegation = Itil::Delegation.current_delegation(reporting_manager_id)
        reporting_manager_user = (Account.current.agents_from_cache.find { |i| i[:user_id] == reporting_manager_id })&.user
        has_view_time_entries_privilege = reporting_manager_user&.privilege?(:view_time_entries) || false
      end

      {
        reporting_manager_id: reporting_manager_id,
        delegatee_id: current_delegation&.delegatee_id,
        has_view_time_entries_privilege: has_view_time_entries_privilege,
        is_reporting_manager: user.is_reporting_manager?,
        agent_timezone: user.time_zone,
      }
    end
  end
end
