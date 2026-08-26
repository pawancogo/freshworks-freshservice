# frozen_string_literal: true

class IntegrationServices::Services::Freshrelease::SlackNotifier
  def initialize(args)
    @single_access_token = args[:single_access_token]
    @event = args[:event]
  end

  def call
    notify_fr if current_workspace || @event.eql?('collab_app_uninstalled')
  end

  private

  def notify_fr
    payload = {"product_api_key": @single_access_token}
    Rails.logger.debug "args to be sent to fr are #{@event}"
    create_response = extend(FreshreleaseConfig).make_api(:slack_event_callbacks, Account.current.fr_app.configs[:inputs][:domain], prepare_params.stringify_keys, payload)
    raise StandardError.new('Slack Register api call failed') if create_response[:status] >= 400
  end

  def prepare_params
    params = {
        "setting":
            {
                "event": @event,
                "details": {
                    "type": 'slack'
                }
            }
    }
    params[:setting][:details][:channel_id] = channel_id if @event.eql?('collab_app_installed')
    params
  end

  def current_workspace
    @_current_workspace ||= ServiceBot::Slack::WorkspaceResource.all.first
  end

  def channel_id
    configs = (current_workspace&.configs || {}).with_indifferent_access
    configs.dig(:inputs, :channel_id) || configs.dig(:channel_id)
  end
end
