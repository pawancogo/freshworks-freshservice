class DomainSearchController < ActionController::Base
  
  # TODO-RAILS3 Need to cross check skiping whole filter chain, now this call is inheirted from 
  # ActionController::Base instead of ApplicationController
  #skip_filter filter_chain
  protect_from_forgery with: :exception
  before_action :ensure_email
  before_action :verify_authenticity_token, if: :web_request?

  DEFAULT_TIMEOUT = 15

  def locate_domain
    users = []
    urls = { agent_portals: [], requester_portals: [] }
    Account.reset_current_account
    valid_user_emails = []
    Sharding.run_on_all_replicas do
      users = UserEmail.preload(user: :account).where(email: params[:user_email]).map(&:user)
      users.each do |user|
        account = user.account
        account.make_current
        if user.agent?
          agent_portal_list = WorkspaceStrategies::Helpers::User.fetch(:agent_accessible_portals, account, user)
          urls[:agent_portals].concat(agent_portal_list)
        else
          requester_portal_list = WorkspaceStrategies::Helpers::User.fetch(:requesters_accessible_portals, account, user)
          urls[:requester_portals].concat(requester_portal_list)
        end # user.agent? if block
        Account.reset_current_account
        valid_user_emails.push(user.email)
      end # users.each do block
    end # run_on_all_replicas block
    urls = merge_global_domains(urls) if other_pod_required?
    urls = remove_duplicate_portals(urls)
    urls_available = (urls[:agent_portals].present? || urls[:requester_portals].present?)
    response_json = { available: urls_available }
    if urls_available
      if digest_verified? # cannot be verified on top, bcz of mobile use case
        response_json.merge!({agent_portals: urls[:agent_portals], requester_portals: urls[:requester_portals]})
      else
        valid_user_emails.uniq!
        UserNotifier.servicedesk_url_reminder(valid_user_emails, urls).deliver_custom if valid_user_emails.present?
      end
    end
    render json: response_json, callback: params[:callback]
  end

  private

    def ensure_email
      render json: { available: false }, callback: params[:callback] if params[:user_email].blank?
    end

    def web_request?
      request.cookies["_itildesk_session"]
    end

    def portal_hash(account_id)
      portal = Portal.find_by(main_portal: true, account_id: account_id)
      { host: portal.host, name: portal.name }
    end

    def remove_duplicate_portals(urls)
      urls[:agent_portals] = urls[:agent_portals].uniq { |portal| [portal[:host], portal[:name]].join(":") }
      urls[:requester_portals] = urls[:requester_portals].uniq { |portal| [portal[:host], portal[:name]].join(":") }
      urls
    end

    def digest_verified?
      params[:digest] && params[:digest] == generate_digest(request.host)
    end

    def generate_digest(host)
      OpenSSL::HMAC.hexdigest(OpenSSL::Digest.new('sha256'), host.chars.sort.join, '')
    end

    def other_pod_required?
      params[:global] && params[:global] == 'true'
    end

    def valid_response?(response)
      response.code == 200 && JSON.parse(response.body) && JSON.parse(response.body)["available"]
    end

    def global_domains
      %w(euc au ind)
    end

    def merge_global_domains(urls)
      global_domains.each do |sub_domain|
        begin
          host = "#{sub_domain}-app.#{AppConfig['base_domain'][Rails.env]}"
          url = "https://#{host}/search_user_domain.json?user_email=#{params[:user_email]}&digest=#{generate_digest(host)}&global=false"
          response = HTTParty.get(url, timeout: DEFAULT_TIMEOUT)
          next unless valid_response?(response)
          parsed_response = JSON.parse(response.body)
          urls[:agent_portals].concat(parsed_response["agent_portals"].each(&:deep_symbolize_keys!)) if parsed_response["agent_portals"].present?
          urls[:requester_portals].concat(parsed_response["requester_portals"].each(&:deep_symbolize_keys!)) if parsed_response["requester_portals"].present?
        rescue => exp
          Rails.logger.error("Error while fetching global_domains for host: #{host}, message: #{exp.message}")
        end
      end
      urls
    end
end
