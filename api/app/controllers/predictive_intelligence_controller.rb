# frozen_string_literal: true
class PredictiveIntelligenceController < ApiApplicationController
  include DefaultLocaleConcern
  include PredictiveIntelligence::Constants
  include GlobalOnlyModuleValidationConcern

  skip_before_action :build_object, :load_object
  before_action :validate_change_suggestion_status, only: [:change_suggestion_status]
  before_action :validate_pi_feature, only: [:change_suggestion_status, :fetch_freddy_config]

  def fetch_freddy_config
    @response_data = []
    freddy_config = Config.predictive_intelligence_config&.with_indifferent_access
    SUGGESTION_NAME_BY_TOKEN.keys.each  do |suggestion_type_token|
      suggestion_type_config = freddy_config&.dig('ticket_response_suggestion', suggestion_type_token)
      @response_data << {
          token: suggestion_type_token,
          state: (suggestion_type_config.present? and suggestion_type_config['state'].boolean?) ? suggestion_type_config['state'] : false,
          disabled: suggestion_type_config.present? ? false : true
      }
    end
    render '/response'
  end

  def change_suggestion_status
    @response_data = {}
    suggestion_token = params[cname]['token']
    suggestion_state = params[cname]['state']
    freddy_config = Config.predictive_intelligence_config
    freddy_config['ticket_response_suggestion'][suggestion_token]['state'] = suggestion_state
    success_save = Config.predictive_intelligence = (freddy_config)
    @response_data[:success], status_code = success_save ? [true, 200] : [false, 400]
    render '/response', status: status_code
  end

  private

  def admin_module
    true
  end

  def validate_change_suggestion_status
    params.require(cname).permit(:token, :state)
    @response_data = { success: false }; render '/response' , status: 400 if ![true, false].include?(params[cname][:state])
    @response_data = { success: false }; render '/response' , status: 400 if !SUGGESTION_NAME_BY_TOKEN.key?(params[cname][:token].to_sym)
  end

  def validate_pi_feature
    @response_data = { success: false }; render '/response' , status: 400 if !current_account.features_included?(:predictive_intelligence)
  end
end
