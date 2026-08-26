# frozen_string_literal: true

module StatusPage
  class CreateStatusPageService
    include Constants

    def initialize(current_context, params, options = {})
      @current_context = current_context
      @params = params
    end

    def perform
      register
      save_config
      send_response
    end

    private

    attr_reader :current_context, :params

    def register
      @response = ProxyService.new({ status_page: payload }, ENDPOINTS[:status_page], :POST).perform
    end

    def current_account
      @account ||= Account.current
    end

    def payload
      params.tap do |hash|
        hash[:account] = account_params
        hash[:workspace] = workspace_params
        hash[:organisation] = organisation_params
        hash[:email_config] = email_config_params
      end
    end

    def account_params
      {
        product_account_id: current_account.id,
        product_subdomain: current_account.full_domain,
        state: ACCOUNT_STATUS[current_account.subscription.state.to_sym]
      }.tap do |hash|
        hash[:id] = StatusPage.account_config.config[:account_id] if StatusPage.account_config
        hash[:flags] = status_page_temp_flags
        hash[:freshid_account_id] = current_account.freshid_account_id
      end
    end

    def workspace_params
      {
        id: current_workspace.display_id,
        state: current_workspace.state
      }
    end

    def organisation_params
      {
        domain: current_account.organisation_domain,
        freshid_org_uid: current_account.organisation_from_cache.org_uid
      }
    end

    def email_config_params
      primary_email_config = current_workspace.primary_email_config
      EmailConfigBlueprint.render_as_hash(primary_email_config, view: :compact)
    end

    def send_response
      parsed_response[:status_page].slice!(:id, :domain, :name)
      parsed_response
    end

    def save_config
      Config.status_page = (Config.status_page_config(current_workspace) || {}).tap do |config|
        config[:account_id] ||= parsed_response[:status_page][:account][:id]
        config[:status_pages] ||= []
        config[:status_pages] << parsed_response[:status_page].slice(:id, :domain, :name, :custom_domain)
        config[:workspace] = current_workspace
      end
    end

    def parsed_response
      @parsed_response ||= JSON.parse(@response.body).deep_symbolize_keys!
    end

    def current_workspace
      @current_workspace ||= if current_context.is_a?(Workspace)
        current_context
      else
        Workspace.new(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, state: 1)
      end
    end

    def status_page_temp_flags
      @flags ||= current_account.flags.slice(*StatusPage.temp_flags)
    end
  end
end
