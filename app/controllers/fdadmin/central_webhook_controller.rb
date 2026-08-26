# frozen_string_literal: true
=begin
  This controller is responsible for handling the central webhook consumer.
=end
module Fdadmin
  class CentralWebhookController < Fdadmin::DevopsMainController
    before_action :initialize_params, only: %i[event_callback]

=begin
  This method is responsible for handling the webhook callback from central.
  If request is processed successfully will be enqueuing the worker.
  return head :accepted if the request is accepted else head :ok
=end
    def event_callback
      return head :ok unless can_process_request?
      SidekiqWorker.enqueue(Central::WebhookConsumer, { account_id: fs_account_id, payload: params.to_hash, type: callback_event })
      head :accepted
    end

    private

=begin
 Overriding the method to verify the signature of the request.
=end
    def verify_signature
      basic_auth_match = /Basic (.*)/.match(request.authorization)
      res = basic_auth_match.present? && basic_auth_match.length > 0 && Fdadmin::Authenticator.valid_central_webhook_secret_key?(basic_auth_match[1])
      head :forbidden unless res
    end

=begin
  This method is responsible for initializing the params required for the webhook consumer.
=end
    def initialize_params
      @config = CentralWebhookConfig[params[:service]]
      @bundle_id = params.dig(:payload, :account, :bundle_identifier).to_i
      @event_type = params[:payload_type].downcase
    end

=begin
  This method is responsible for checking whether the request can be processed or not.
  return true/false
=end
    def can_process_request?
      return true if params[:payload_type].in?(%w[bulk_record_export_operation_completed WALLSTREET_METERING_CONSUMPTION_ALERT_EVENT]) # No Need to verify this for archived export
      return false if !@config['events'].include?(params['payload_type']) || fs_account_id.blank?
      case @event_type
      when 'account_created'
        return params.dig('payload', 'account', 'alias').eql?(@config['filter_value'])
      end
    end

=begin
  This method is responsible for fetching the fs_account_id from redis
  return freshservice account id - which is used for Account Context in the worker.
=end
    def fs_account_id
      case params[:payload_type]
      when 'bulk_record_export_operation_completed'
        return params.dig(:payload, :product_tenant_id)
      when 'WALLSTREET_METERING_CONSUMPTION_ALERT_EVENT'
        return params.dig(:payload, :product_account_id)
      end
      redis_key = Itil::RedisKeys::FRESHCHAT_SIGNUP_CALLBACK % { bundle_id: "fid_#{@bundle_id}" }
      BaseRedis.get_key(redis_key)
    end

=begin
  This method is responsible for returning the callback event name.
  ex: account_created_event_callback
=end
    def callback_event
      @callback_event ||= "#{@event_type}_event_callback"
    end
  end
end
