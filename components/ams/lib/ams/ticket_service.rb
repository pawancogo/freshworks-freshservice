# frozen_string_literal: true

module Ams
  class TicketService
    include Constants

    def initialize(params)
      @params = params
    end

    # We would need to rescue here with nil, as there is nil check when replacing placeholder with value
    # https://github.com/freshdesk/itildesk/blob/prestaging/vendor/gems/liquid/lib/liquid/context.rb#L233-L236
    # Else if there is an exception like ResClient 404 not found,
    # https://github.com/freshdesk/itildesk/blob/prestaging/vendor/gems/liquid/lib/liquid/block.rb#L111-L113
    # It replaces the value with "Liquid error: #{e.message}"
    # Raises restclient exception when its 404 and when AMS is down/any issues it raises Circuitbox::ServiceFailureError/Circuitbox::OpenCircuitError
    def primary_alert(retries = 2, retry_interval = 1)
      return Alert.instance unless Ams.enabled_in_current_account?

      response = ProxyService.new({}, format(CHANNEL_ENDPOINTS[:primary_alert], { id: @params[:incident_id] }), :GET).perform
      # add response success checks?
      alert_hash = JSON.parse(response.body)['alert']&.slice(*Alert::ALERT_ATTRS)
      alert_hash.present? ? Alert.new(alert_hash) : Alert.instance
    # can we catch only the network exceptions here?
    rescue RestClient::NotFound
      # added this logger to check the frequency of 404 occurring in race case scenario
      # https://freshworks.freshrelease.com/ws/FS/tasks/FS-139805
      retries -= 1
      if retries.positive?
        Rails.logger.info("-- WF:PrimaryAlert Retrying in #{retry_interval} seconds (#{retries} attempts remaining)...")
        sleep retry_interval
        retry
      else
        Rails.logger.info('--- WF:PrimaryAlert resulted in 404 after retry ---')
        Alert.instance
      end
    rescue RestClient::Exception, Circuitbox::ServiceFailureError, Circuitbox::OpenCircuitError => e
      # to avoid making calls for each field(from ticket.rb in case @primary_alert is nil) in case there is no alert returned from AMS for the incident
      Rails.logger.info("--- WF:PrimaryAlert error occurred with message: #{e.message} and backtrace #{e.backtrace}---")
      Rails.logger.info(response.body) if response.present?
      Alert.instance
    end

    def alert_count
      # needs to be moved to channel endpoint, not yet moved
      params = { filter: [{ 'condition' => 'incident_id', 'operator' => 'in', 'value' => @params[:incident_id] }].to_json }
      response = ProxyService.new(params, ENDPOINTS[:filter], :GET).perform
      JSON.parse(response.body).dig('meta', 'total_count').to_i
    end
  end
end
