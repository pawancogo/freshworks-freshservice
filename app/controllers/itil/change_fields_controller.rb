class Itil::ChangeFieldsController < Itil::CustomFormFieldsController

  before_action  :process_attach_ci_option, :process_public_attachment_option, only: :update

  STATIC_FIELDS = ["default_change_window"]
  DEFAULT_CHANGE_FIELDS = ['default_requester', 'default_backout_plan', 'default_change_impact', 'default_change_plan', 'default_change_reason', 'planning_field'].deep_freeze
  PORTAL_VISIBLE_DEFAULT_CHANGE_FIELDS = (DEFAULT_CHANGE_FIELDS + ['default_status']).deep_freeze
  VISIBLE_IN_PORTAL = 'visible_in_portal'.freeze
  EDITABLE_IN_PORTAL = 'editable_in_portal'.freeze
  REQUIRED_IN_PORTAL = 'required_in_portal'.freeze
  DISPLAY_TO_AGENTS = 'display_to_agents'.freeze
  DEFAULT_CHANGE_APPROVERS_FIELD = %w(default_requester default_subject default_description default_priority default_status default_agent default_impact default_planned_start_date default_planned_end_date).freeze
  DEFAULT_POSITIONED_FIELDS = %w(default_change_reason default_change_impact default_change_plan default_backout_plan planning_field default_change_window default_workspace)

  def scoper(account = current_account)
    Workspace.current.change_fields.visible
  end

  def index
    static_fields = scoper.select { |field| field if field.field_type.in?(STATIC_FIELDS) }
    @static_field_json = field_to_json(static_fields)
    @planning_fields = field_to_json(planning_scoper)
    @ci_fields_json = Cmdb::AssetAssociationConfigFields.get_headers_for(:change) if Account.current.features_included?(:cmdb)
    ws_field = Account.current.change_fields.where(field_type: 'default_workspace')
    @ws_field_json = field_to_json(ws_field)
    respond_to do |format|
      @form_field_json = field_to_json
      format.html { @form_field_json }
      format.xml  { render :xml => scoper.to_xml }
      format.json { render :json => @form_field_json.concat(@static_field_json) }
    end
  end

  def module_name
    "Change"
  end

  def planning_scoper(account = current_account)
    Workspace.current.change_planning_fields.visible
  end

  def update
    Rails.logger.error("Persisting asset association config failed for Account: #{Account.current.id}, Module: Change, Config: #{ActiveSupport::JSON.decode(params[:assetAssociationConfig])}") if params[:assetAssociationConfig].present? && !Cmdb::AssetAssociationConfigFields.persist_asset_fields_config(params[:assetAssociationConfig], :change)
    super
  end

  def enqueue_reverse_sync
    if valid_reverse_sync?
      SidekiqWorker.enqueue(Sandbox::ReverseSyncWorker, {
        table_name: 'Itil::CustomFormField',
        module_name: 'Itil::ChangeField',
        deleted_record_ids: @deleted_field_ids,
        user_id: User.current.id
      })
      SidekiqWorker.enqueue(Sandbox::ReverseSyncWorker, {
        table_name: 'Itil::CustomFormField',
        module_name: 'Itil::ChangeAnalysisField',
        deleted_record_ids: @deleted_field_ids,
        user_id: User.current.id
      })
    end
    super
  end

  private

  def schedule_field_reset_job
    super
    SidekiqWorker.enqueue(Itil::ChangeManagement::FlushMandatoryFields, {field_ids: @schedule_field_reset_field_id_name.keys,
         acts_as_tenant: true,
         account_id: current_account.id,
         portal_id: Portal.current&.id}) if @schedule_field_reset_field_id_name.present?
  end

  def label_name(field)
    if field.is_a?(Itil::ChangeAnalysisField)
      field.label
    elsif Account.current.change_fields_rename? && field.editable_label?
      Itil::ChangeField.change_fields_custom_labels[field.name.to_sym]
    else
      super
    end
  end

  def planning_fields
    Itil::ChangeAnalysisField::PLANNING_FIELDS
  end

  def field_to_delete(field_details)
    if field_details[:field_type].in?(planning_fields)
      data_source = planning_scoper
      @field_type = :planning_field
    else
      data_source = scoper
    end
    data_source.find field_details[:id]
  end

  def serialize_fields(field_details)
    field_details[:field_options] ||= {}
    field_details[:field_options]['meta'] ||= {}
    default_fields = DEFAULT_CHANGE_FIELDS.include?(field_details[:field_type])
    default_portal_visibility = PORTAL_VISIBLE_DEFAULT_CHANGE_FIELDS.include?(field_details[:field_type])
    meta_fields = {
      visible_in_portal: get_field_value(field_details, VISIBLE_IN_PORTAL) || default_portal_visibility,
      editable_in_portal: get_field_value(field_details, EDITABLE_IN_PORTAL) || default_fields,
      required_in_portal: get_field_value(field_details, REQUIRED_IN_PORTAL),
      visible_in_approvals_page: get_field_value(field_details, VISIBLE_IN_APPROVALS_PAGE)
    }
    meta_fields[:visible_in_approvals_page] = true if DEFAULT_CHANGE_APPROVERS_FIELD.include?(field_details[:field_type])
    meta_fields[:populate_users] = get_field_value(field_details, 'populate_users'.freeze) if field_details[:field_type] == 'default_requester'
    meta_fields[:display_to_agents] =  field_details.delete(:display_to_agents) if field_details[:field_type] == 'custom_content'
    field_details[:field_options]['meta'].merge!(meta_fields)
    field_details
  end

  def get_field_value(field_details, portal_field_config)
    # ws field position reset will have portal_field_config inside field_options's meta. Hence the below handling is needed.
    field_key = field_details.key?(portal_field_config.to_sym) ? field_details : field_details[:field_options]['meta']
    portal_config_value = field_key.with_indifferent_access.delete(portal_field_config.to_sym)
    portal_config_value = [true, false].include?(portal_config_value) ? portal_config_value : false
  end

  def custom_field_serialize?
    true
  end

  def add_meta_info(field)
    meta_hash = {
      helptext: field.helptext,
      placeholder: field.placeholder,
      level2_placeholder: field.level2_placeholder,
      level3_placeholder: field.level3_placeholder
    }
    meta_hash.merge!(add_rfc_meta_info(field))
    meta_hash.merge!(get_label_meta(field[:field_options])) if field[:field_options] && field.editable_label?
    meta_hash
  end

  def add_rfc_meta_info(field)
    field_options = field[:field_options]
    @field_options = field_options ? JSON.parse(field_options) : {} rescue {}
    rfc_meta_hash = {
      visible_in_portal: get_rfc_fields_data(VISIBLE_IN_PORTAL),
      editable_in_portal: get_rfc_fields_data(EDITABLE_IN_PORTAL),
      required_in_portal: get_rfc_fields_data(REQUIRED_IN_PORTAL),
      visible_in_approvals_page: DEFAULT_CHANGE_APPROVERS_FIELD.include?(field[:field_type]) ? true : get_rfc_fields_data(VISIBLE_IN_APPROVALS_PAGE)
    }
    rfc_meta_hash[:display_to_agents] = get_rfc_fields_data(DISPLAY_TO_AGENTS) if field[:field_type] == 'custom_content'
    rfc_meta_hash
  end

  def get_label_meta(field_options)
    field_options = JSON.parse(field_options) rescue {} if field_options
    {
      label_changed: (field_options.dig('meta', 'label_changed') || false)
    }
  end

  def get_rfc_fields_data(meta_field)
    @field_options.dig('meta'.freeze, meta_field) || false
  end

  def clear_mod_cache
    super
    clear_change_planning_fields_cache
    Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Itil::ChangeAnalysisField', workspace_id: Workspace.current.display_id)
  end

  def form_fields_list
    scoper.select { |field| !STATIC_FIELDS.include?(field.field_type) }
  end

  def process_meta_info(field_details)
    help_text = field_details.delete(:helptext)
    placeholder = field_details.delete(:placeholder)
    level2_ph = field_details.delete(:level2_placeholder)
    level3_ph = field_details.delete(:level3_placeholder)

    details = (field_details[:field_options] || {})
    details["meta"] ||= {}
    details["meta"]["helptext"] = RailsFullSanitizer.sanitize(help_text) if help_text.present?
    details["meta"]["placeholder"] = RailsFullSanitizer.sanitize(placeholder) if placeholder.present?
    if field_details[:field_type].eql?("nested_field") || field_details[:field_type].eql?("default_category")
      details["meta"]["level2_placeholder"] = RailsFullSanitizer.sanitize(level2_ph) if level2_ph.present?
      details["meta"]["level3_placeholder"] = RailsFullSanitizer.sanitize(level3_ph) if level3_ph.present?
    end
    details["choices"] = field_details[:choices] if Itil::ChangeConstants::FIELD_TYPES_FOR_CUSTOMIZABLE_CHOICES.include?(field_details[:field_type])
    field_details[:field_options] = details if (details["meta"].present? || details["choices"].present?)
  end
  def process_attach_ci_option
      ci_fields = ActiveSupport::JSON.decode params["cmdbJsonData"] if params["cmdbJsonData"].present?
      return unless ci_fields

      if (ci_fields["attach_ci_visible"])
        Itil::ChangeField.set_ci(current_account.id, ci_fields["attach_ci_visible"], ci_fields["portal_ci_search"])
      else
        Itil::ChangeField.set_ci(current_account.id, false, false)
      end
    end

  def position_update?(field_details, indx) # overridden - we should not allow users to update the position of change window and planning fields
    DEFAULT_POSITIONED_FIELDS.include?(field_details[:field_type]) ? false : super(field_details, indx)
  end
end
