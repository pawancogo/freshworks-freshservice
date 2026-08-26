class AccountAdditionalSettings < ApplicationRecord

  self.table_name =  "account_additional_settings" 
  self.primary_key = :id
  
  include AccountAdditionalSettings::AdditionalSettings

  belongs_to_account
  serialize :supported_languages, Array
  serialize :secret_keys, Hash
  validates_length_of :email_cmds_delimeter, :minimum => 3, :message => I18n.t('email_command_delimeter_length_error_msg')
  #currency added for itil; ^ used to override the default prefixing of field name
  validates_inclusion_of :currency_symbol, :in => AccountConstants::CURRENCY_LIST, 
                                           :message => "^" + I18n.t('account.invalid_currency_symbol'), :if => :currency_symbol_changed?
  after_update :handle_email_notification_outdate, :if => :had_supported_languages?
  after_commit :clear_cache
  after_commit :push_changes_to_central_v2, on: :update
  serialize :additional_settings, Hash
  after_update :reset_connector_app_auto_recharge, if: :auto_collection_updated?
  after_commit :trigger_analytics_update, if: :show_all_tickets_updated?
  validate :validate_bcc_emails, :validate_supported_languages, :validate_flags
  before_create :set_default_secret_keys
  before_create :set_default_catalog_category_sort_order
  before_create :enable_personalized_signup_settings, if: -> { account.id.odd? && !account.cloned_account? }
  before_create :enable_onboarding_questionnaire, if: -> { !account.id.odd? && !account.cloned_account? }
  before_update :restore_workspace_mode_if_missing, if: :additional_settings_changed?

  alias_attribute :api_name, :account_id

  include ::FreshidConcerns::Syncable

  def self.json_patch_columns
    [:flags]
  end

  def handle_email_notification_outdate
    if saved_change_to_supported_languages?
    	removed = supported_languages_before_last_save - supported_languages
    	added = supported_languages - supported_languages_before_last_save

      if removed.present?
        DynamicNotificationTemplate.delete_templates_of_languages(removed)

        if account.kbase_multilingual_enabled?
          Solution::Article.delete_articles_of_languages(removed)
          Solution::Category.delete_translations(removed)
          Solution::Folder.delete_translations(removed)
        end

        MultiLingual::LanguageMapping.destroy_translations(removed)

        removed.each do |lang|
          CustomTranslate.destroy_for(lang)
          CustomTranslate.clear_cache(lang)
        end
        CustomTranslate.disable! unless account.itil_attachments.custom_translations.exists?
      end

    	added.each do |l|
    		DynamicNotificationTemplate.activate!(l)
    	end
    end
  end

  def had_supported_languages?
    !supported_languages_before_last_save.nil?
  end

  def validate_bcc_emails
    (bcc_email || "").split(",").each do |email|
      errors.add(:base,"Invalid email: #{email}") unless email =~ AccountConstants::EMAIL_SCANNER_VALIDATOR
    end
  end

  def set_default_secret_keys
    self.secret_keys ||= {} 
    self.secret_keys[:attachment_secret] ||= SecureToken.generate
  end

  def title
    account.name
  end

  def flags=(val)
    raise 'unsupported flag' unless check_flags(val)
    super(val)
  end

  def update_additional_settings(input_hash, merge = true)
    update(additional_settings: merge ? additional_settings.merge(input_hash) : input_hash)
  end

  def auto_collection_updated?
    return false unless saved_change_to_attribute?(:additional_settings) && additional_settings.key?(:auto_collection)
    old_value = previous_changes[:additional_settings]&.first&.dig(:auto_collection)
    new_value = additional_settings[:auto_collection]
    old_value.present? && old_value != new_value
  end

  # Detect if show_all_tickets changed (for after_update callback)
  def show_all_tickets_updated?
    return false unless saved_change_to_attribute?(:additional_settings)
    old_value = previous_changes[:additional_settings]&.first&.dig(:show_all_tickets)
    new_value = additional_settings[:show_all_tickets]
    old_value != new_value
  end

  # Getter - returns current checkbox state
  def show_all_tickets
    additional_settings[:show_all_tickets] || false
  end

  private

  def clear_cache
    account.clear_account_additional_settings_from_cache
  end

  def validate_supported_languages
    if ((supported_languages || []) - Language.all_codes).present?
      errors.add(:supported_languages, I18n.t('accounts.multilingual_support.supported_languages_validity'))
      return false
    end
    return true
  end

  def validate_flags
    unless check_flags(flags)
      errors.add(:flags, 'unsupported value')
      return false
    end
    true
  end

  def check_flags(val)
    val.nil? || val.is_a?(Hash)
  end

  def push_changes_to_central_v2
    params = account.send(:collect_properties_v2).tap do |hsh|
      hsh[:account_id] = account.id.to_s
      hsh[:full_domain] = account.full_domain
      hsh[:central_operation] = :update
      hsh[:payload_type] = 'account_update'.freeze
      hsh[:event_uuid] = account.event_uuid || account.generate_event_id
    end

    ws_limit_changes = max_workspaces_limit_changes
    if ws_limit_changes.present?
      params[:central_changes][:model_changes] ||= {}
      params[:central_changes][:model_changes].merge!(ws_limit_changes)
      params[:accept] = true # so that hypertrail will consume
    end

    LoadBalancedSidekiqWorker.enqueue(FreshPipe, {
      params: params,
      version: 2
    })
  end

  def max_workspaces_limit_changes
    ws_limit_changes = additional_settings_changes_for(:max_workspaces_limit)
    return if ws_limit_changes.blank?

    # assuming default limit if configured limit is deleted
    ws_limit_changes[:max_workspaces_limit][0] ||= Workspace::WORKSPACE_LIMIT
    ws_limit_changes[:max_workspaces_limit][1] ||= Workspace::WORKSPACE_LIMIT

    return if ws_limit_changes[:max_workspaces_limit][0] == ws_limit_changes[:max_workspaces_limit][1]

    ws_limit_changes
  end

  def additional_settings_changes_for(key)
    return unless previous_changes.include?(:additional_settings)
    return unless previous_changes[:additional_settings][0].is_a?(Hash) && previous_changes[:additional_settings][1].is_a?(Hash)

    previous_value = previous_changes[:additional_settings][0][key]
    current_value  = previous_changes[:additional_settings][1][key]

    return if previous_value == current_value

    { key => [previous_value, current_value] }
  end

  def should_hypertrail_consume?(action, model_changes)
    return false if action == :update && ( model_changes.blank? || model_changes.keys.any? { |key| [:ticket_display_id, :time_zone, :session_timeout, :ssl_enabled, :helpdesk_name].include?(key) } )
    true
  end

  def set_default_catalog_category_sort_order
    self.additional_settings ||= {}
    self.additional_settings[:catalog_category_sort_order] = Catalog::Category::CATEGORY_SORT_ORDER[:az]
  end

  def enable_personalized_signup_settings
    flags.merge!({ grow_usr_act_mandate: true }.stringify_keys) if enable_signup_user_activation_mandatory?
  end

  def enable_onboarding_questionnaire
    flags.merge!({ grow_onboarding_questions: true }.stringify_keys) if enable_new_onboarding_questions?
  end

  def enable_signup_user_activation_mandatory?
    BaseRedis.key_exists?(Redis::RedisKeys::ENABLE_SIGNUP_USER_ACTIVATION_MANDATORY)
  end

  def enable_new_onboarding_questions?
    BaseRedis.key_exists?(Redis::RedisKeys::ENABLE_NEW_ONBOARDING_QUESTIONNAIRE)
  end

  def reset_connector_app_auto_recharge
    config = account.addon_configurations.connector_app_config.first
    return if config.blank? || !config.auto_recharge_enabled
    config.auto_recharge_enabled = false
    config.save
  end

  def trigger_analytics_update
    flag_value = show_all_tickets
    Rails.logger.info("[ERM] Triggering analytics update for account #{account.id} → #{flag_value}")
    SidekiqWorker.enqueue(Reports::TicketClassificationPatchWorker, {})
  end

  # Restores single_workspace_mode key if it was removed due to corrupted updates. FS-333652
  def restore_workspace_mode_if_missing
    return if additional_settings.key?(:single_workspace_mode) ||
      ::Account.current&.mode.blank? ||
      !::WorkspaceStrategies::Helpers::AccountSignup.fetch('restore_ws_mode_account_settings') ||
      !::Workspace.non_global_ws_exists?

    single_ws_mode = !::WorkspaceStrategies::Helpers::AccountSignup.fetch('more_than_one_workspace')
    ::Rails.logger.info "[AccountAdditionalSettings] Restoring :single_workspace_mode key. value: #{single_ws_mode}  #{additional_settings_was}  #{additional_settings}"
    additional_settings[:single_workspace_mode] = single_ws_mode
  end
end
