# frozen_string_literal: true
module Admin
  class DkimConfigService < ApplicationService
    attr_reader :domain, :selector, :action, :account_id

    def initialize(domain:, selector: nil, action:, account_id: nil)
      @domain = domain
      @selector = selector
      @action = action
      @account_id = account_id
    end

    def call
      safe_send(action)
    end

    def self.create_dkim_config(email_config)
      domain_name = get_domain(email_config)
      return unless valid_dkim_domain?(domain_name)
      dkim_config = Account.current.dkim_configs.find_by(email_domain: domain_name)
      return create_dkim_entry(email_config, domain_name) if dkim_config.nil?
      return if email_config.dkim_config_id.eql?(dkim_config.id)
      update_dkim_config(email_config: email_config, id: dkim_config.id)
    end

    def self.remove_or_update_dkim_config(email_config, dkim_config)
      if dkim_config.email_domain.eql?(get_domain(email_config))
        # domain matched and default server return
        return if email_config.smtp_mailbox.nil?
        # case: when email config updated from default to custom server nullify dkim config
        # to destroy dkim config entry in db
        update_dkim_config(email_config: email_config)
      end
      return dkim_config.destroy if dkim_config.allow_destroy?
      update_dkim_config(email_config: email_config)
    end

    def self.valid_dkim_domain?(domain)
      return if domain.blank?
      !DkimConfigConstants::INVALID_DOMAINS.any? do |public_domain|
        public_domain = Regexp.escape(public_domain)
        domain.downcase =~ /(^.*\.#{public_domain}$)|(^#{public_domain}$)/
      end
    end

    private

    def self.get_domain(email_config)
      email_config.reply_email.split('@').last.downcase
    end

    def self.create_dkim_entry(email_config, domain)
      dkim_config = Account.current.dkim_configs.create(email_domain: domain.downcase)
      update_dkim_config(email_config: email_config, id: dkim_config.id) if dkim_config.persisted?
    end

    def self.update_dkim_config(email_config:, id: nil)
      email_config.update_column(:dkim_config_id, id)
    end

    def create
      render_response(make_client_request(
        body: build_dkim_config,
        config_keys: [:dkim, :configure_domain],
        method: 'post'))
    end

    def verify
      params = {
        accountId: current_account.id,
        domain: domain
      }
      render_response(make_client_request(
        body: params,
        config_keys: [:dkim, :verify_domain],
        method: 'post'))
    end

    def delete
      params = {
        accountId: account_id || current_account.id,
        domain: domain
      }
      render_delete_response(make_client_request(params: params,
        config_keys: [:dkim, :remove_domain],
        method: 'delete'))
    end

    def log_with_tags(msg)
      Rails.logger.tagged('DKIM') { Rails.logger.info(msg) }
    end

    def build_dkim_config
      {
        accountId: current_account.id,
        signingDomain: domain,
        subDomain: DkimConfigConstants::SUB_DOMAIN
      }.merge!(get_dkim_selector)
    end

    def get_dkim_selector
      return { selector: DkimConfigConstants::DEFAULT_SELECTOR } if selector.nil?
      {
        selector1: "#{DkimConfigConstants::DEFAULT_SELECTOR}#{selector}",
        selector2: "#{DkimConfigConstants::DEFAULT_SELECTOR}#{selector + 1}",
        selector3: "#{DkimConfigConstants::DEFAULT_SELECTOR}#{selector + 2}"
      }
    end

    def render_response(response)
      return { success: true, response: response.body } if response.status.eql?(200)
      render_failure_response(response)
    end

    def render_delete_response(response)
      return { success: true } if response.status.eql?(204)
      render_failure_response(response)
    end

    def render_failure_response(response)
      log_with_tags("acc:#{current_account.id}, body:#{response.body}")
      return { success: false } if response.status.between?(400, 499)
      raise StandardError.new(:service_unavailable)
    end

    def make_client_request(body: nil, config_keys:, method:, params: nil)
      EmailServiceProxy.new(
        body: body,
        config_keys: config_keys,
        request_method: method,
        params: params
      ).call
    end
  end
end
