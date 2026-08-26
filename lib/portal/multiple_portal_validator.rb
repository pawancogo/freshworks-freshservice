# frozen_string_literal: true
# rubocop:disable Style/ClassAndModuleChildren, Cop/CopDisableFinder
class Portal::MultiplePortalValidator < ApiValidation
  attr_accessor :name, :portal_url, :workspaces, :configs, :description, :mapped_workspaces, :workspace_display_ids

  def initialize(params: {}, id: nil)
    super(params, nil)
    # ApiValidation#set_instance_variables recurses into nested hashes; preferences['sso_redirect']
    # includes an 'id' key that would overwrite @id (portal PK) with the sso id returned.
    @id = id
    @params = params
  end

  validates :name, data_type: { rules: String, required: true }
  validates :description, data_type: { rules: String, allow_nil: true }, custom_length: { maximum: 2000, message: :too_long }
  validate :active_client_mapping, if: -> { !Account.current.esm_multiple_portals_itsm? }
  validates :portal_url, data_type: { rules: String, required: true }, unless: -> {
    Account.current.esm_multiple_portals_itsm? || skip_main_portal_validation?
  }
  validates :workspaces, data_type: { rules: Array, required: true }, if: -> { Account.current.features_included?(:multiple_portals) }
  validate :dedicated_client_mapping
  validate :msp_client_removal
  validate :invalid_workspaces, if: -> { !Account.current.esm_multiple_portals_itsm? }
  validates :configs, data_type: { rules: Hash, required: false }, if: -> { Account.current.mee_multiple_portals_erm?  }
  validate_for_account :name_validation, mode: :itsm, if: -> { Account.current.esm_multiple_portals_itsm? }
  validate_for_account :active_client_mapping, mode: :msp, if: -> { !Account.current.esm_multiple_portals_itsm? }
  validate_for_account :portal_url_mandatory_validation, mode: :msp, if: -> { Account.current.esm_multiple_portals_itsm? }
  validate_for_account :portal_url_validation, mode: :itsm, if: -> { Account.current.esm_multiple_portals_itsm? }
  validate_for_account :invalid_workspaces, mode: :msp, if: -> { Account.current.esm_multiple_portals_itsm? }
  validate_for_account :mapped_workspaces_mandatory, mode: :itsm, if: -> { Account.current.esm_multiple_portals_itsm? && !Account.current.msp_enabled? }
  validate_for_account :invalid_workspaces_itsm, mode: :itsm, if: -> { Account.current.esm_multiple_portals_itsm? && !Account.current.msp_enabled? }
  validate_for_account :virtual_agent_all_workspaces_validation, mode: :itsm, if: -> { Account.current.esm_multiple_portals_itsm? && !Account.current.msp_enabled? && @mapped_workspaces == Portal::Constants::MAPPED_WORKSPACES_SPECIFIC }
  validate_for_account :workspaces_mandatory, mode: :itsm, if: -> { Account.current.esm_multiple_portals_itsm? && !Account.current.msp_enabled? }


  private

  def invalid_workspaces_itsm
    return if !create_action? && !@params.key?(:workspace_display_ids)
    return if @mapped_workspaces == Portal::Constants::MAPPED_WORKSPACES_ALL
    return if @workspaces.include?(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
    return if @workspaces.size == passed_workspaces.size
    errors.add(:workspaces, message: I18n.t('flash.portal.create.invalid_workspace'))
  end

  def invalid_workspaces
    return unless Account.current.features_included?(:multiple_portals)
    return if @workspaces&.size == passed_workspaces.size
    errors.add(:workspaces, message: I18n.t('flash.portal.create.invalid_client'))
  end

  def active_client_mapping
    return unless Account.current.features_included?(:multiple_portals)
    return if (inactive_clients = passed_workspaces.reject(&:active?)).empty?
    errors.add(:workspaces, message: I18n.t('flash.portal.create.inactive_client', clients: inactive_clients.map(&:name).join(', ')))
  end
  def dedicated_client_mapping
    return unless Account.current.features_included?(:multiple_portals)
    # Can not map all clients to another portal to current portal which makes another portal inaccessible
    return unless dedicated_client
    errors.add(:workspaces, message: I18n.t('flash.portal.create.dedicated_client', client_name: dedicated_client.name))
  end

  def msp_client_removal
    # Only for updates, if the portal already has the msp client and the payload does not have it, we will throw an error
    return unless Account.current.features_included?(:multiple_portals)
    return if create_action? || !portal.msp_client
    return if passed_workspaces.exists?(display_id: Client::MSP_CLIENT_DISPLAY_ID)
    errors.add(:workspaces, message: I18n.t('flash.portal.update.msp_client'))
  end

  def create_action?
    @id.blank?
  end

  def passed_workspaces
    @_passed_workspaces ||= WorkspaceStrategies::Helpers::Portal.fetch('passed_workspaces_query', Account.current, @workspaces)
  end

  def dedicated_client
    passed_workspaces.find do |client|
      client.portal && client.portal != portal && (client.portal.workspaces.ids - passed_workspaces.ids).empty?
    end
  end

  def portal
    return unless @id
    @_portal ||= Account.current.portals.find_by(id: @id)
  end

  def portal_url_changed?
    return true if create_action?
    return false unless portal.present? && @params.key?(:portal_url)
    portal.portal_url != @portal_url
  end

  def mapped_workspaces_mandatory
    return if @mapped_workspaces.present? && [Portal::Constants::MAPPED_WORKSPACES_ALL, Portal::Constants::MAPPED_WORKSPACES_SPECIFIC].include?(@mapped_workspaces)
    errors.add(:mapped_workspaces, message: I18n.t('flash.portal.create.mapped_workspaces_required'))
  end

  def workspaces_mandatory
    return if @mapped_workspaces == Portal::Constants::MAPPED_WORKSPACES_ALL
    return if @mapped_workspaces == Portal::Constants::MAPPED_WORKSPACES_SPECIFIC && @workspaces.present? && @workspaces.is_a?(Array)
    errors.add(:workspaces, message: I18n.t('flash.portal.create.workspaces_required'))
  end

  def virtual_agent_all_workspaces_validation
    validate_all_workspaces_required(:virtual_agent, 'flash.portal.update.virtual_agent_requires_all_workspaces')
  end

  def validate_all_workspaces_required(config_key, error_message_key)
    return if @configs.blank?
    config_value = @configs.with_indifferent_access[config_key]
    return if config_value.blank?
    return unless config_value[:enabled].to_s.to_bool

    portal_workspace_ids = fetch_portal_workspace_ids
    return unless portal_workspace_ids

    all_workspace_ids = Account.current.workspaces.visible.pluck(:display_id)
    unmapped_workspaces = all_workspace_ids - portal_workspace_ids

    errors.add(:configs, message: I18n.t(error_message_key)) if unmapped_workspaces.present?
  end

  def fetch_portal_workspace_ids
    if @workspaces.present?
      passed_workspaces.map(&:display_id)
    elsif portal.present?
      portal.workspaces.pluck(:display_id)
    end
  end

  def name_validation
    if create_action? || Account.current.msp_enabled?
      errors.add(:name, message: I18n.t('errors.messages.blank')) if @name.blank?
      return
    end

    # For update: if name key is provided in params, it must not be empty
    return unless @params.key?(:name)
    errors.add(:name, message: I18n.t('errors.messages.blank')) if @name.blank?
  end

  def portal_url_mandatory_validation
    return if skip_main_portal_validation?
    return if portal_url_present?

    # MSP mode: portal_url is always mandatory
    errors.add(:portal_url, message: I18n.t('errors.messages.blank'))
  end

  def portal_url_validation
    return if skip_main_portal_validation?

    validate_msp_portal_url
    validate_update_portal_url
  end

  def validate_msp_portal_url
    return if portal_url_present?
    return unless Account.current.msp_enabled?

    errors.add(:portal_url, message: I18n.t('errors.messages.blank'))
  end

  def validate_update_portal_url
    return unless @params.key?(:portal_url)
    return unless portal.present? && portal.portal_url.present? && portal_url_changed?

    validate_blank_portal_url
    validate_auto_generated_portal_url
  end

  def validate_blank_portal_url
    return if @portal_url.present?

    errors.add(:portal_url, message: I18n.t('errors.messages.blank'))
  end

  def validate_auto_generated_portal_url
    base_domain = Helpdesk::HOST[Rails.env.to_sym]
    return unless base_domain.present? && @portal_url.present? && @portal_url.end_with?(".#{base_domain}")

    errors.add(:portal_url, message: I18n.t('flash.portal.update.cannot_edit_auto_generated_portal_url'))
  end

  def skip_main_portal_validation?
    portal.present? && portal.main_portal?
  end

  def portal_url_present?
    @params.key?(:portal_url) && @portal_url.present?
  end
end
