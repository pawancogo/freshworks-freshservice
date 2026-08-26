class AnalyticReportsController < ApiApplicationController
  include Itil::AnalyticReports::AuthHelper
  include FreshreleaseConfig
  skip_before_action :load_object, only: [:platform_token, :export_fr]
  before_action :validate_uuid, only: [:export]
  def export
    begin
      export_url = SCHEDULE_EXPORT_URL % { uuid: params[:id] }
      response = HTTParty.get(export_url, {
          headers: { 'Content-Type' => 'application/json',
                      'auth'    => user_authorization_token(current_user),
                      'appName' => WorkspaceStrategies::Helpers::Analytics.fetch('client_name') },
          timeout: 3,
      })
      if response.success?
        redirect_to(response['response'], status: :found)
        return
      end
      render_data({ message: response["message"], code: response.code })
    rescue => ex
      Rails.logger.error "[FV-EXPORT] Schedule data export failed due to #{ex.message} with #{ex.backtrace.join('\n')}"
      render_data({ message: 'Internal Server error', code: 500 })
    end
  end

  def export_fr
    begin
      response = Integrations::Freshrelease::Client.new&.get_pm_analytics_export_data(params[:id])
      if response[:success] && response[:response]
        redirect_to(response[:response], status: :found)
        return
      end
      render_data({ message: response[:message], code: response[:http_code] })
    rescue => ex
      Rails.logger.error "[FV-EXPORT] Schedule data export failed due to #{ex.message} with #{ex.backtrace.join('\n')}"
      render_data({ message: 'Internal Server error', code: 500 })
    end
  end

  def platform_token
    access_denied and return unless ::Account.current.freddy_insights_feature?
    render_data({token: Analytics::PlatformToken.auth})
  end

  private

  def validate_uuid
    regex = /^[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/
    render_error_and_return(:bad_request, 400) unless regex.match?(params[:id])
  end

  def feature_name
    FeatureConstants::FRESHVISUALS
  end
end
