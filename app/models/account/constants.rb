class Account
  module Constants
    extend ActiveSupport::Concern

  PLANS_AND_FEATURES = ::AccountFeatures::PLANS_AND_FEATURES
  # Features Lost list during downgrade will be shown in the same order in which features are listed here.
  # Default feature when creating account has been made true :surveys & ::survey_links $^&WE^%$E
    
  SELECTABLE_FEATURES = ::AccountFeatures::SELECTABLE_FEATURES

  AI_AGENT_STUDIO_FIELDS = %w[full_domain name admin_email mode freshid_account_id].freeze

  ITIM_SELECTABLE_FEATURES = ::AccountFeatures::ITIM_SELECTABLE_FEATURES
  ITAM_SELECTABLE_FEATURES = ::AccountFeatures::ITAM_SELECTABLE_FEATURES


  ALL_ITIM_FEATURES = [:it_infra_mgmt_growth, :it_infra_mgmt_pro, :it_infra_mgmt_enterprise].flat_map { |plan| PLANS_AND_FEATURES.dig(plan, :features).to_a }.uniq.freeze

  MSP_SELECTABLE_FEATURES = ::AccountFeatures::MSP_SELECTABLE_FEATURES
  # This list below is for customer portal features list only to prevent from adding addition features
  ADMIN_CUSTOMER_PORTAL_FEATURES =  [
    :anonymous_tickets, :open_solutions, :auto_suggest_solutions, :portal_requester_search,
    :google_signin, :signup_link, :captcha, :requester_share_tickets
  ].freeze
  
  #Features to be added/dropped via callbacks for actions other than plan change. Used in feature_dependents.rb
  DEPENDANT_FEATURES = {
    itil_modules: [:itil_custom_reporting, :delegate_approvals, :form_templates, :request_for_change, :devops_platform],
    service_catalog: [:delegate_approvals],
    layout_customization: [:css_customization,:survey_links],
    contract: [:delegate_approvals],
    instance_management: [:instance_management_enable]
  }.freeze

  COMMON_MAIN_PORTAL_ATTRIBUTES = [:language, :id].freeze
  REBRAND_FIELDS = %w(main_portal_attributes).freeze
  UPDATE_PORTAL_PREFERENCE_FIELDS = [main_portal_attributes: [:id, logo_attributes: [:content], preferences: [:logo_link, :tab_color, :theme_id, :classic_ui_enabled, :modern_tab_color, :apply_dew_color]]].freeze
  UPDATE_FIELDS = [:time_zone, :time_format, :ticket_display_id, main_portal_attributes: [:name, :portal_url, :language, :id, preferences: [:logo_link, :header_color, :tab_color, :bg_color, :contact_info, :classic_ui_enabled, :modern_tab_color, :apply_dew_color]], account_additional_settings_attributes: [:date_format, :currency_symbol, :id, :supported_languages, :show_all_tickets]].freeze
  SUPPORTED_UPDATE_LANGUAGES_FIELDS = [main_portal_attributes: COMMON_MAIN_PORTAL_ATTRIBUTES, account_additional_settings_attributes: [:id, supported_languages: [], additional_settings: [portal_languages: []]]].freeze
  UPDATE_LANGUAGES_FIELDS = [main_portal_attributes: COMMON_MAIN_PORTAL_ATTRIBUTES, account_additional_settings_attributes: [:id]].freeze
  CHANGE_URL_FIELDS = [main_portal_attributes: COMMON_MAIN_PORTAL_ATTRIBUTES, account_additional_settings_attributes: [:id]].freeze


  class_methods do
    def get_reserved_domains_from_redis
      $redis_others.SMEMBERS(Itil::RedisKeys::RESERVED_DOMAINS) 
    end

    def reserved_domains 
      MemoizeUntil.hour(:reserved_domains) { get_reserved_domains_from_redis } 
    end

    def get_reserved_domains_regex_from_redis
      $redis_others.SMEMBERS(Itil::RedisKeys::RESERVED_DOMAINS_REGEX)
    end

    def reserved_domains_regex
      MemoizeUntil.hour(:reserved_domains_regex) { get_reserved_domains_regex_from_redis }
    end
  end 
  end
end
