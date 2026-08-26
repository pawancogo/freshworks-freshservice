# A big thanks to http://blog.arkency.com/2014/05/mastering-rails-validations-objectify/ !!!!
class Ticket::TicketDelegator < BaseDelegator
  include BusinessRules::ExecControllerMethods
  attr_accessor :ticket_fields, :associate_problem_id, :associate_change_id, :changes_initiating_ticket , :changes_initiated_by_ticket , :ember_api, :current_context, :bypass_mandatory

  validate :group_responder_mapping, if: -> { (attr_changed?('responder_id') || attr_changed?('group_id')) }
  validate :group_presence, if: -> { group_id && attr_changed?('group_id') }
  validate :responder_presence, if: -> { responder_id && attr_changed?('responder_id') }
  validate :email_config_presence,  if: -> {  email_config_id && attr_changed?('email_config_id') }
  validates :email_config, presence: true, if: -> { !errors.include?(:email_config_id) && email_config_id && attr_changed?('email_config_id') }
  validate :requester_validate, if: -> { requester_id && attr_changed?('requester_id') }
  validate :requested_for_validate
  validates :custom_field_via_mapping_with_category,  custom_field: { custom_field_via_mapping_with_category:
                              {
                                validation_context: :validation_context,
                                validatable_custom_fields: proc { |x| ::Ticket::TicketsValidationHelper.custom_dropdown_fields(x) },
                                drop_down_choices: proc { |x| ::Ticket::TicketsValidationHelper.custom_dropdown_field_choices(current_context: x.current_context) },
                                multiselect_drop_down_choices: proc { |x| ::Ticket::TicketsValidationHelper.custom_multiselect_dropdown_field_choices(current_context: x.current_context) },
                                category_field_choices: proc { ::Ticket::TicketsValidationHelper.default_category_field_choices },
                                nested_field_choices: proc { |x| ::Ticket::TicketsValidationHelper.custom_nested_field_choices(current_context: x.current_context) },
                                required_based_on_status: proc { |x| x.required_based_on_status? },
                                required_attribute: proc { |x| x.not_required_for_ember? },
                                section_field_mapping: proc { |x| x.section_validation_for_ember? },
                                request_params: proc { |x| x.request_params_hash }
                              }
                            }, if: -> { ticket_fields && agent_scope_only? }
  validate :problem_id_presence, if: -> { associate_problem_id }
  validate :change_id_presence, if: -> { associate_change_id }
  validate :department_presence, if: -> { department_id && attr_changed?('department_id_value') }
  validate :validate_assets, if: -> { @assets }
  validate :validate_impacted_services, if: -> { @impacted_services }
  validate :validate_change_id, if: -> { @changes_initiating_ticket.present? || @changes_initiated_by_ticket.present? }
  validate :workspace_access, if: -> { Account.current.msp_client_acl? && @ticket.responder_id.present? }

  def initialize(record, options)
    @ticket = record
    @ticket_fields = options[:ticket_fields]
    @associate_problem_id = options[:associate_problem_id]
    @associate_change_id = options[:associate_change_id]
    options[:custom_fields] ||= custom_lookup_field_values if Account.current.ticket_custom_lookup?
    check_params_set(options[:custom_fields]) if ParamsHelper.hash_like?(options[:custom_fields])
    check_params_set(options[:category_fields]) if !options[:category_fields].blank?
    @assets = options[:assets]
    @impacted_services = options[:impacted_services]
    @changes_initiating_ticket = options[:changes_initiating_ticket] || options[:change_initiating_ticket]
    @changes_initiated_by_ticket = options[:changes_initiated_by_ticket] || options[:change_initiated_by_ticket]
    @requested_for_id = options[:requested_for_id] if options.key?(:requested_for_id)
    @ember_api = options[:ember_api]
    @bypass_mandatory = options[:bypass_mandatory]
    @current_context = options[:current_context]
    @request_params = options[:custom_fields]
    @action = options[:action]
    super record
  end

  def problem_id_presence
    if !@ticket.workspace.features_included?(:itil_modules) || !User.current.privilege?(:view_problems)
      @errors.add(:associate_problem_id, message: :"User/plan does not have permissions to link problem_id", associate_problem_id: @associate_problem_id)
      return
    end
    problem_validator = Itil::MultiAssociationValidation.new(items: @associate_problem_id, item_type: Itil::ApiItilConstants::ITIL_ASSOCIATION_TYPES[:problem], item_column: :display_id)
    if !problem_validator.valid?
      @errors.add(:associate_problem_id, message: :"Invalid problem", associate_problem_id: @associate_problem_id)
    end
    @associate_problem_id = problem_validator.permitted_items.first.try(:id)
  end

  def change_id_presence
    if !@ticket.workspace.features_included?(:itil_modules) || !User.current.privilege?(:view_changes)
      @errors.add(:associate_change_id, message: :"User/plan does not have permissions to link change_id", associate_change_id: @associate_change_id)
      return
    end

    change = Account.current.itil_changes.visible.find_by(display_id: associate_change_id)
    @associate_change_id = change.try(:id)
    self.associate_change_id = @associate_change_id
    return unless change.nil?
    @errors.add(:associate_change_id, message: :"Change id does not exist", associate_change_id: @associate_change_id)
  end

  def requester_validate
    # using base scoper to get the requester based on requester_id
    requester = WorkspaceStrategies::Scoper::Base.new(mod: :associated_users, workspace: @ticket.workspace).call.where(id: requester_id).first
    if requester.nil?
      @errors.add(:requester_id, message: CustomTranslate.by_strategy('helpdesk.tickets.invalid', value: :requester))
    else
      errors[:requester_id] << :user_blocked if requester.blocked?
    end
  end

  def requested_for_validate
    return unless defined?(@requested_for_id) && @requested_for_id.nil?
    @errors.add(:requested_for_id, message: :invalid_requester_for_id)
  end

  def department_presence
    # using base scoper to get the department based on department_id
    department = WorkspaceStrategies::Scoper::Base.new(mod: :departments, workspace: @ticket.workspace).call.where(id: department_id).first
    if department.nil?
      @errors.add(:department_id, message: CustomTranslate.by_strategy('helpdesk.tickets.invalid', value: 'Department'))
    end
  end

  def group_presence # this is a custom validate method so that group cache can be used.
    # groups from cache are global for msp and local for itsm
    # itsm : workspace.groups_from_cache, msp: current_account.groups_from_cache
    group = WorkspaceStrategies::Scoper::Base.new(mod: :groups_from_cache, workspace: @ticket.workspace).call.detect { |x| group_id == x.id }
    if group.nil?
      errors.add(:group,  message: :"Invalid group_id")
    else
      self.group = group
    end
  end

  def responder_presence 
    responder = Account.current.agents_details_from_cache.detect { |x| x.id == responder_id }
    if responder.nil?
      errors.add(:responder, message: :"Invalid responder_id")
    else
      self.responder = Account.current.users.technicians.where(id: responder.id).first# resetting entire obj here as cache fetches only selected attributes
    end
  end

  def group_responder_mapping
    # msp agent groups are global and for itsm its local
    # itsm : workspace.agent_groups, msp: current_account.agent_groups
    mapping_result = WorkspaceStrategies::Scoper::Base.new(mod: :agent_groups, workspace: @ticket.workspace).call.where(user_id: responder_id, group_id: group_id, observer: false).exists?
    return if mapping_result
    if (bypass_mandatory_fields_check? || !responder_mandatory?) && @action.eql?('update') && group_id && attr_changed?('group_id') && !attr_changed?('responder_id')
      @ticket[:responder_id] = nil
    elsif responder_id && group_id
      errors.add(:agent_group_id, message: :"Assigned agent isn't a member of the group.")
    end
  end

  def responder_mandatory?
    validate_business_rules(:agent, :edit_form, {responder_id: nil}, nil, @ticket, false, nil, {render: false} )
    return true if @ticket.errors.include?(:business_rules)
    agent_form_field_mandatory = ticket_fields.select { |x| x.name.eql?('agent') && x.default && (x.required || (x.required_for_closure && resolved_status?)) }.any?
    return false unless agent_form_field_mandatory
    br_unmandate_list.exclude?("responder_id")
  end

  def email_config_presence
    scoper = WorkspaceStrategies::Scoper::Base.new(mod: :all_email_configs, workspace: @ticket.workspace).call
    email_config = scoper.where(id: email_config_id).first
    if email_config.nil?
      errors.add(:email_config_id, message: CustomTranslate.by_strategy('helpdesk.tickets.invalid_email_config'))
    else
      return if email_config.group_id.nil?
      workspace_id = email_config.workspace_id
      workspace_permission = User.current.workspace_privileges.find_by(workspace_id: workspace_id)
      errors.add(:email_config_id, :inaccessible_value) and return false if workspace_permission.nil?
      if !workspace_permission.all_tickets_permission && Account.current.restricted_compose_enabled? && (workspace_permission.group_tickets_permission || workspace_permission&.assigned_tickets_permission)
        accessible_email_config = email_config.group_id.nil? || User.current.agent_groups.exists?(group_id: email_config.group_id)
        errors.add(:email_config_id, :inaccessible_value) unless accessible_email_config
      end
    end
  end

  # rubocop:disable Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity
  def validate_change_id
    unless @ticket.workspace.features_included?(:itil_modules) && User.current.privilege?(:view_changes)
      @errors.add(:change, message: :"User/plan does not have permissions to link change")
      return
    end
    change_cause_error_key = @changes_initiating_ticket.is_a?(Integer) ? :change_initiating_ticket : :changes_initiating_ticket
    change_error_key = @changes_initiated_by_ticket.is_a?(Integer) ? :change_initiated_by_ticket : :changes_initiated_by_ticket
    if @changes_initiating_ticket && @changes_initiated_by_ticket
      @errors.add(change_cause_error_key, message: :"Duplicate change id") && return  if (Array(@changes_initiating_ticket) & Array(@changes_initiated_by_ticket)).present?
    end
    # Adding it separately, since api will have both change_initiating_ticket and change_initiated_by_ticket ids in req payload.
    if @changes_initiating_ticket
      common_change_cause_validator = Itil::MultiAssociationValidation.new(items: @changes_initiating_ticket , item_type: Itil::ApiItilConstants::ITIL_ASSOCIATION_TYPES[:change_cause], item_column: :display_id)
      if !common_change_cause_validator.valid? || @action.eql?('update') && (common_change_cause_validator.permitted_items.map(&:id) & Array(@ticket.changes_attribute_for_getter)).present?
        @errors.add(change_cause_error_key, message: :"Invalid change", change_cause_error_key => @changes_initiating_ticket)
      end
      @changes_initiating_ticket = common_change_cause_validator.permitted_items.map(&:id)
    end

    return unless @changes_initiated_by_ticket
    common_changes_validator = Itil::MultiAssociationValidation.new(items: @changes_initiated_by_ticket , item_type: Itil::ApiItilConstants::ITIL_ASSOCIATION_TYPES[:change], item_column: :display_id)
    if !common_changes_validator.valid? || @action.eql?('update') && (common_changes_validator.permitted_items.map(&:id) & Array(@ticket.change_causes_attribute_for_getter)).present?
      @errors.add(change_error_key, :"Invalid change", change_error_key => @changes_initiated_by_ticket)
      @error_options[change_error_key] = { change_error_key => @changes_initiated_by_ticket }
    end
    @changes_initiated_by_ticket = common_changes_validator.permitted_items.map(&:id)
  end
  # rubocop:enable Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity

  def workspace_access
    return if @ticket.responder.nil? || WorkspaceStrategies::Helpers::User.fetch(:workspace_access, @ticket.responder, @ticket.workspace_id)
    errors.add(:workspace_id, :user_not_in_workspace, workspace_id: @ticket.workspace_id)
  end

  def validate_assets
      asset_feature = FeatureConstants::CMDB
      unless Account.current.features_included?(asset_feature)
        errors.add(:assets, message: :"The Cmdb feature(s) is/are not supported in your plan", assets: @associate_ci)
        return
      end
    if @assets.is_a?(Array)
      if @assets.present?
        valid_assets = Account.current.config_items.permissible(User.current).active.where(display_id: @assets).select(:id, :display_id, :name, :impact, :workspace_id)
        asset_display_ids = valid_assets.map(&:display_id)
        invalid_assets = @assets.reject { |asset| asset_display_ids.include?(asset) }
      end
      #when "assets": [], destroy all assets associated
      @ticket.cmdb_requests_attributes = { assets: valid_assets || [], delete_existing_assets: !@ticket.new_record? } and return if invalid_assets.blank?
      errors.add(:assets, :invalid_assets, assets: invalid_assets)
    end
  end

  def validate_impacted_services
    return unless valid_impacted_service_request?
    permissible_assets = Account.current.config_items.services.permissible(User.current).active.where(display_id: @impacted_services).select(:id, :display_id)
    service_display_ids = permissible_assets.map(&:display_id)
    service_ids = permissible_assets.map(&:id)
    invalid_services = @impacted_services.reject { |asset| service_display_ids.include?(asset) }
    @ticket.cmdb_requests_attributes = { 'item_ids' => service_ids, 'cmdb_request_type' => 'service', delete_existing_assets: !@ticket.new_record? } and return if invalid_services.blank?
    errors.add(:impacted_services, :invalid_services, mpacted_services: invalid_services)
  end

  def bypass_mandatory_fields_check?
    @bypass_mandatory.eql?(true) || !!@bypass_mandatory.try(:to_bool)
  end

  def required_based_on_status?
    !bypass_mandatory_fields_check? && resolved_status?
  end

  def resolved_status?
    [::Ticket::ApiTicketConstants::CLOSED, ::Ticket::ApiTicketConstants::RESOLVED].include?(status.to_i)
  end

  def not_required_for_ember?
    @ember_api ? false : (bypass_mandatory_fields_check? ? false : :required)
  end

  def section_validation_for_ember?
    @ember_api ? {} : ::Ticket::TicketsValidationHelper.section_field_parent_field_mapping
  end

  def request_params_hash
    @request_params
  end

  def self.validate_scenario_id(scenario_rule, scenario_id)
    errors = { errors: {}, error_options: {} }
    if scenario_rule.nil?
      errors[:errors][:invalid_scenario_id] = :invalid_id
      errors[:error_options][:invalid_scenario_id] = { id: scenario_id }
    else
      return if scenario_rule.visible_to_me?
      errors[:errors][:access_denied] = :access_denied
    end
    return errors[:errors], errors[:error_options]
  end

  private

  def agent_scope_only?
    true
  end

  def check_service_features
    {message: :require_feature, options: { feature: [:service_awareness, :cmdb].join(',') }} unless Account.current.features_included?(:service_awareness) && Account.current.features_included?(:cmdb)
  end

  def check_impacted_services_ticket_type_support
    {message: :invalid_impacted_services_ticket_type, options: { impacted_services: @impacted_services }} unless @ticket.ticket_type.blank? || [TicketConstants::MAJOR_INCIDENT, TicketConstants::INCIDENT].include?(@ticket.ticket_type)
  end

  def valid_impacted_service_request?
    service_error = check_service_features || check_impacted_services_ticket_type_support
    if service_error.present?
      errors.add(:impacted_services, service_error[:message], **service_error[:options])
      return false
    end
    impacted_services_valid?
  end

  def impacted_services_valid?
    @impacted_services.is_a?(Array) && @impacted_services.present?
  end

  def custom_lookup_field_values
    lookup_data = @ticket.all_lookup_field_data
    return if lookup_data.blank?
    Account.current.all_ticket_lookup_fields.values.each_with_object({}) { |field, custom_field_hsh| custom_field_hsh[field.name] = lookup_data[field.prefered_ff_col] if field.bo_lookup? && lookup_data[field.prefered_ff_col].present? }
  end
end
