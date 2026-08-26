# frozen_string_literal: true

module Itil::Pcr
  extend ActiveSupport::Concern
  include RedisDisplayId::Enabler
  include ::SearchConcerns::Esv2CentralSync
  include ApiChangeManagementHelper

  included do

    enable_redis_display_id key_proc: Proc.new {
      "#{$redis_namespace}:#{Redis::RedisKeys.key( :"#{name.demodulize.downcase}_display_id", Account.current.id)}"
    }

    alias_attribute :responder_id, :owner_id
    validate :assigning_deactivated_agent?, if: -> { User.current }

    scope :permissible , lambda { |user, privilege = nil|
      module_name = name.demodulize.downcase.to_sym
      priv = privilege || CommonConstants::VIEW_PRIVILEGE_MAPPING[module_name]

      query = Workspace::PermissibleQuery::Pcr.build(user, module_name, priv)
      where(query)
    }

    belongs_to :workspace, class_name: 'Workspace', primary_key: :display_id

    def self.agent_permission(user, privilege = nil)
      user_id = user.id
      priv_class = name.demodulize.downcase.to_sym
      priv = privilege || CommonConstants::VIEW_PRIVILEGE_MAPPING[priv_class]
      query = Workspace::PermissibleQuery::Pcr.build(user, priv_class, priv)
      query
    end
  end

  def all_attachments
    attachments + cloud_files
  end

  def edit_privilege
    User.current.privilege?(edit_privilege_key, self)
  end

  def workspace
    Workspace.current_workspace(workspace_id)
  end

  def workspace_id=(value)
    ActiveRecord::Base.transaction do
      nullify_workspace_fields(value) if !new_record? && value.to_i != workspace_id # todo: global field (disabled)choice will be handled later
      write_attribute(:workspace_id, value)
    end
  end

  def workspace_name
    workspace.try(:name)
  end

  def custom_global_dropdowns_tags
    @global_dropdown_tags if check_preprocess_global_fields?
  end

  def custom_global_dropdowns_values
    @global_dropdown_values if check_preprocess_global_fields?
  end

  def custom_global_paragraphs
    @global_paragraph_values  if check_preprocess_global_fields?
  end

  def custom_global_boolean_tags
    @global_boolean_tags if check_preprocess_global_fields?
  end

  def check_preprocess_global_fields?
    @check_preprocess_global_fields if(defined?(@check_preprocess_global_fields))
    @check_preprocess_global_fields = preprocess_global_fields
  end

  def validate_workspace
    return if workspace.it_like_template?
    errors.add(:workspace, I18n.t("itil.change.workspace_error"))
  end
  private

  def assigning_deactivated_agent?
    return unless owner_id_changed? && owner_id && account.deactivated_agents_from_cache.detect { |agent| agent.user_id == owner_id }.present?
    errors.add(:owner_id, I18n.t("js_translations.deactivation.agent_msg"))
  end

  def reopened_now_from_resolved_status?
    self.class::RESOLVED_STATUSES.include?(changes.dig(:status, 0)) && self.class::RESOLVED_STATUSES.exclude?(status)
  end

  def check_deactivated_agent?
    return unless reopened_now_from_resolved_status? && owner&.deactivated_agent?
    self.owner_id = nil
  end

  def nullify_workspace_fields(ws_val)
    mod_name = self.class.name.demodulize.downcase
    nullify_params = workspace.safe_send("all_#{mod_name}_fields_from_cache").each_with_object({}) do |field, hsh|
      next if field.is_default_field? || field.global_field? || field.field_type.eql?('custom_content')
      hsh[field.name] = (field.is_a?(Itil::ChangeField) && field.all_multi_select_field?) ? [] : nil
    end
    nullify_params = handle_ws_lifecycle(ws_val, nullify_params) if is_a?(Itil::Change)
    assign_attributes(nullify_params)
  end

  def preprocess_global_fields
    @global_dropdown_values, @global_dropdown_tags, @global_boolean_tags, @global_paragraph_values = [], [], [], []
    workspace.safe_send("#{mod_type.downcase}_fields_from_cache").each do |field|
      next unless %w(custom_dropdown custom_boolean custom_text nested_field custom_checkbox).include?(field.field_type) && field.global_field?
      case field.field_type
      when 'custom_dropdown', 'nested_field'
        global_dd_choices(field, 'picklist_values')
      when 'custom_boolean', 'custom_checkbox'
        @global_boolean_tags = Itil.const_get("#{mod_type}Field")::GLOBAL_FIELD_COLUMNS[:custom_checkbox].each_with_object([]) { |column_name, bool_true_columns| bool_true_columns << column_name if additional_data&.safe_send(column_name).present? }
      when 'custom_text'
        value = additional_data&.safe_send(field.column_name)
        @global_paragraph_values << CGI.unescapeHTML(value) if value.present?
      end
    end
    true
  end

  def global_dd_choices(field, type)
    choice = find_choice(field, field.safe_send(type))
    return if choice.blank?
    @global_dropdown_tags << choice.display_id
    @global_dropdown_values << choice.value
    return unless field.nested_field?
    custom_nested_fields(field, choice)
  end

  def custom_nested_fields(field, choice)
    field.nested_fields.each do |nested_field|
      choice = find_choice(nested_field, choice.sub_picklist_values)
      break if choice.blank?
      @global_dropdown_values << CGI.unescapeHTML(choice.value)
      @global_dropdown_tags << choice.display_id
    end
  end

  def find_choice(field, possible_choices)
    value = additional_data&.safe_send(field.column_name)
    return nil if value.blank?
    possible_choices.index_by { |choice| CGI.unescapeHTML(choice.value) }&.safe_send(:[], CGI.unescapeHTML(value))
  end

  def handle_ws_lifecycle(ws_id, nullify_params)
    nullify_params[:change_window_id] = nil
    matching_lifecycle = StateMachine::StateFlow.find_by_sql(matching_ws_lifecycle_query(ws_id, change_type)).first
    state_flow_id = matching_lifecycle.present? ? matching_lifecycle.id : nil
    nullify_params[:state_flow_id] = state_flow_id
    return nullify_params if matching_lifecycle.blank?
    nullify_params[:status] = matching_lifecycle.state_list.first
    nullify_params
  end
end
