class Support::Integrations::HttpRequestProxyController < ApplicationController
  include Integrations::AppsUtil
  include Redis::IntegrationsRedis
  
  skip_before_action :check_privilege
  before_action { |c| c.check_customer_app_access c.params[:app_name] }
  before_action :verify_domain

  DOMAIN_WHITELIST = "INTEGRATION_WHITELISTED_DOMAINS"

  def fetch
    httpRequestProxy = HttpRequestProxy.new
    http_resp = httpRequestProxy.fetch(params, request);
    http_resp[:plain] = http_resp.delete(:text) if http_resp.present?
    response.headers.merge!(http_resp.delete('x-headers')) if http_resp['x-headers'].present?
    render plain: http_resp[:plain], status: http_resp[:status], content_type: http_resp[:content_type]
  end

  private
    def verify_domain
      begin
        parsed_url = URI.parse(params[:domain])
        parsed_url = URI.parse("#{request.protocol}#{params[:domain]}") if parsed_url.scheme.nil?
        whitelisted = is_value_in_set?(DOMAIN_WHITELIST, parsed_url.host)
        unless whitelisted
          main_domain_regex = /^(?:(?>[a-z0-9-]*\.)+?|)([a-z0-9-]+\.(?>[a-z]*(?>\.[a-z]{2})?))$/i
          main_domain = parsed_url.host.gsub(main_domain_regex, '\1')
          whitelisted = is_value_in_set?(DOMAIN_WHITELIST, main_domain)
        end

        unless whitelisted
          Rails.logger.error "582bd05be5202a24d353d56978d95a8e10f48d6bWHITELIST #{parsed_url.host} is not in the whitelist for account id: #{current_account.id}"
          render plain: 'Not Found', status: :not_found
        end
      rescue Exception => e
        NewRelic::Agent.notice_error(e,{:custom_params => {:account_id => current_account.id, :url => params[:domain] }})
        render plain: 'Not Found', status: :not_found
      end
    end
end