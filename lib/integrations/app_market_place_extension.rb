module Integrations
  module AppMarketPlaceExtension
    extend ActiveSupport::Concern
    include ::Marketplace::Constants
    included do
      include ::Marketplace::HelperMethods

      after_create :marketplace_app_create, :if => :native_app?
      after_update :marketplace_app_update, :if => :native_app?
      after_destroy :marketplace_app_delete, :if => :native_app?
    end

    private

    def marketplace_app_create
      begin
        raise "Api Failed" unless app_updates('install', parse_app_name(application.name), configs)
      rescue => e
        Rails.logger.info "Marketplace create Api Failed: #{e}"
        self.errors.add(:base, "Marketplace Api Failed")
        raise ActiveRecord::Rollback
      end
    end

    def marketplace_app_update
      begin
        raise "Api Failed" unless app_updates('update', parse_app_name(application.name), configs)
      rescue => e
        Rails.logger.info "Marketplace update Api Failed: #{e}"
        self.errors.add(:base, "Marketplace Api Failed")
        raise ActiveRecord::Rollback
      end
    end

    def marketplace_app_delete
      begin
        raise "Api Failed" unless app_updates('uninstall', parse_app_name(application.name))
      rescue => e
        Rails.logger.info "Marketplace delete Api Failed: #{e}"
        self.errors.add(:base, "Marketplace Api Failed")
        raise ActiveRecord::Rollback
      end
    end

    def app_updates(method_name, app_name, configs = nil)
      # return true if Rails.env.development?
      mkt_obj = ::Marketplace::MarketPlaceObject.new
      if account.freshid_org_v2_enabled?
        params = { extension_id: MarketplaceConfig::MKP_EXTENSION_IDS[application.name], type: ::Marketplace::Constants::EXTENSION_TYPE[:ni],
                   organisation_id: account.organisation.org_uid, freshid_account_id: account.freshid_account_id }
      else
        ni_latest_result = mkt_obj.send(:ni_latest_details, app_name)
        return false if mkt_obj.send(:error_status?, ni_latest_result)
        params = ni_latest_result.body.symbolize_keys
        params.merge!({type: ::Marketplace::Constants::EXTENSION_TYPE[:ni]})
      end
      extn_details = mkt_obj.send(:extension_details, params[:extension_id], params[:type])
      return false if mkt_obj.send(:error_status?, extn_details)
      @extension = extn_details.body

      params.merge!(paid_app_params) if ['install', 'uninstall'].include?(method_name)

      params.merge!({
        configs: secure_configs(configs),
        enabled: ::Marketplace::Constants::EXTENSION_STATUS[:enabled]
      }) if ['install', 'update'].include?(method_name)
      ext_result = mkt_obj.send("#{method_name}_extension", params)
     
      return false if mkt_obj.send(:error_status?, ext_result)
      true
    end

    def parse_app_name app_name
      (CLONED_APP_LIST.include? app_name) ? "#{app_name}-freshservice" : app_name
    end

    def secure_configs(configs)
      configs[:__meta] = { secure: SECURE_IPARAMS_CONFIG_KEYS }
      configs
    end
  end
end