# frozen_string_literal: true
class Itil::ApiItilDelegator < BaseDelegator
  attr_reader :current_context

  include Change::MatchingWindowsHelper
  include TimestampFieldsDelegatorConcern
  validate :group_presence, if: -> { group_id && attr_changed?('group_id') }
  validate :department_presence, if: -> {department_id && attr_changed?('department_id')}
  validate :agent_presence,      if: -> { owner_id && attr_changed?('owner_id') }
  validate :group_owner_mapping, if: -> { owner_id && group_id && (attr_changed?('owner_id') || attr_changed?('group_id')) && errors[:agent_id].blank? && errors[:group_id].blank? }
  validate :change_presence, if: -> {@assoc_changes}
  validate :requester_id_presence, if: -> {requester_id && attr_changed?('requester_id')}
  validates :custom_field_via_mapping_with_category, itil_change_field: { custom_field_via_mapping_with_category:{
                                                                            validatable_custom_fields: proc {|x| x.custom_dropdown_fields},
                                                                            drop_down_choices: proc { |x| x.custom_dropdown_field_choices},
                                                                            multiselect_drop_down_choices: proc { |x| x.custom_multiselect_drop_down_choices },
                                                                            category_field_choices: proc{|x| x.default_category_field_choices},
                                                                            nested_field_choices: proc {|x| x.custom_nested_field_choices},
                                                                            required_based_on_status: proc { |x| x.required_based_on_status? },
                                                                            required_attribute: proc { |x| x.not_required_for_ember? },
                                                                            ignore_string: :allow_string_param
  }}
  validate :asset_presence, if: -> { @assets }
  validate :change_window_presence, if: -> { @type == "CHANGE" && errors[:assets].blank? && (change_window_id && attr_changed?('change_window_id')) }
  validate :check_associated_problem, if: -> { (@ticket || @tickets ) && @type == 'PROBLEM' }
  validate :ticket_type_for_problem, if: -> { (@ticket || @tickets ) && @type == 'PROBLEM' }
  validate :check_associated_change, if: -> { @ticket && @type == 'CHANGE' }
  validate :ticket_type_for_change, if: -> { @ticket && @type == 'CHANGE' }
  validate :validate_attachments, on: :create, if: -> { Current.private_api? && @attachments.present? && @type != 'RELEASE' }

  def initialize(record, options)
    @account = Account.current
    @fields = options[:fields]
    @type = options[:type]
    @assoc_changes = options[:associate_changes]
    @assets = options[:assets]
    @ticket = options[:ticket]
    @tickets = options[:tickets]
    @current_context = options[:current_context]
    @attachments = options[:attachments]
    @ember_source = options[:ember_source]
    @fields_to_validate = options[:custom_fields] || {}
    check_params_set(options[:custom_fields]) if ParamsHelper.hash_like?(options[:custom_fields])
    if !options[:category_fields].empty?
      check_params_set(options[:category_fields])
      @fields_to_validate.merge!(options[:category_fields].transform_keys(&:to_s))
    end
    super(record)
  end
  def department_presence
    department = Account.current.departments.find_by(id: department_id)
    return unless department.nil?
    @errors.add(:department_id, message: 'Invalid department_id', department_id: department_id)
  end

  def change_presence
    if !Account.current.features_included?(:itil_modules) || !User.current.privilege?(:view_changes)
      @errors.add(:associated_change_ids, message: "User/plan does not have permissions to link change_id")
      return
    end
    associate_change = Account.current.itil_changes.visible.permissible(User.current).where(display_id: @assoc_changes)
    invalid_changes = @assoc_changes - associate_change.pluck(:display_id)
    associated = associate_change.pluck(:release_id).compact.present?
    if invalid_changes.present?
      errors.add(:associated_change_ids, :invalid_list, list: invalid_changes.join(', '))
    elsif associated
      change_ids = associate_change.select{|x| x.release_id.present?}&.map(&:display_id)
      errors.add(:associated_change_ids, :release_change_already_associated, change_id: change_ids.join(', '))
    end
  end

  def group_presence # this is a custom validate method so that group cache can be used.
    group = current_context.groups_from_cache.detect { |x| group_id.to_i == x.id }
    if group.nil?
      errors.add(:group_id, message: 'Invalid group_id', group_id: group_id)
    else
      self.group = group
    end
  end

  def agent_presence
    agent = current_context.agents_from_cache.detect { |x| owner_id == x.user_id }
    return unless agent.nil?
    @errors.add(:agent_id, message: 'Invalid agent_id', agent_id: owner_id)
  end

  def change_window_presence
    # As assets are not yet associated with the change model,
    # append the valid ones here manually to have proper validation for matching windows.
    self.config_items = @permissible_assets if @permissible_assets.present?
    maintenance_options = get_windows(matching_events(self, 'maintenance_events'), workspace_id).select(:id, :start_time, :locked)
    # Remove the manually associated assets and set cmdb_requests again once matching windows fetch is done.
    if @permissible_assets.present?
      self.config_items = []
      self.cmdb_requests_attributes = { assets: @permissible_assets || [], delete_existing_assets: !new_record? }
    end
    window = maintenance_options&.detect { |x| change_window_id == x.id }
    return unless window.nil? || window.start_time.utc < Time.now.utc || window.locked?

    @errors.add(:maintenance_window_id, message: 'Invalid maintenance_window_id', maintenance_window_id: change_window_id)
  end

  def group_owner_mapping
    mapping_result = current_context.agent_groups.participant.where(user_id: owner_id, group_id: group_id).exists?
    @errors.add(:agent_id, message: "Assigned agent isn't a member of the group.") unless mapping_result
  end

  def requester_id_presence
    requester = Account.current.users.find_by(id: requester_id)
    return unless requester.nil?
    @errors.add(:requester_id, message: "Invalid requester_id", requester_id: requester_id)
  end

  def required_based_on_status?
    itil_status = @type.eql?('RELEASE') ? 'COMPLETED' : 'CLOSED'
    status.respond_to?(:to_i) && Object.const_get("Itil::#{@type.capitalize}Constants::#{itil_status}") == status.to_i
  end

  def not_required_for_ember?
    @ember_source ? false : :required
  end

  def custom_dropdown_fields
    fields = @ember_source ? @fields.select { |x| @fields_to_validate.key?(x.name) } : @fields
    fields.select { |x| !x.deleted }.each_with_object([]) do |field, arr|
      if field.nested_field? || field.field_type == 'default_category'
        arr.push(field)
        field.nested_fields.each{|nm| arr.push(nm)}
      elsif Itil::CustomFormField::DROPDOWN_FIELD.include?(field.field_type)
        arr.push(field)
      end
    end
  end

  def default_category_field_choices
    { "category"=>
      Account.current.category_picklist_values.includes(:sub_picklist_values).collect do |c|
        [c.value, c.sub_picklist_values.collect { |c| [c.value, c.item_picklist_values.collect { |c| c.value } ] }.to_h]
      end.to_h
    }
  end

  def custom_dropdown_field_choices
    @custom_dropdown_choices_hash ||= @fields.select { |x| x.field_type == "custom_dropdown" }.collect do |x|
      [x.name, x.picklist_values.collect{|m| m.value}.flatten.uniq]
    end.to_h
  end

  def custom_multiselect_drop_down_choices
    @custom_multi_dropdown_choices_hash ||= {}.tap { |hsh| current_context.change_multi_select_fields_from_cache.values.each { |x| hsh[x.name] = x.change_picklist_value_from_cache.map { |f| Nokogiri::HTML(f[:value]).text }.compact } }
  end

  def custom_nested_field_choices
    current_context.send("#{@type.downcase}_nested_fields_from_cache").collect { |x| [x.name, x.api_nested_choices] }.to_h
  end

  def check_associated_problem
    if @ticket && @ticket.list_problems.present?
      itil_error(:ticket_id, I18n.t('validation.ticket_association.problem.already_associated'))
    elsif @tickets && @tickets.select { |tkt| tkt.list_problems.present? }.present?
      itil_error(:already_associated, I18n.t('validation.ticket_association.problem.multiple_already_associated'))
    end
  end

  def ticket_type_for_problem
    if @ticket && !(@ticket.incident? || @ticket.alert?)
      itil_error(:ticket_id, I18n.t('validation.ticket_association.problem.incident_association'))
    elsif @tickets && @tickets.select { |tkt| !(tkt.incident? || tkt.alert?) }.present?
      itil_error(:ticket_ids, I18n.t('validation.ticket_association.problem.incidents_association'))
    end
  end

  def check_associated_change
    itil_error(:ticket_id, I18n.t('validation.ticket_association.change.already_associated_change')) if @ticket.list_changes.present?
  end

  def ticket_type_for_change
    itil_error(:ticket_id, I18n.t('validation.ticket_association.change.both_association')) unless @ticket.incident? || @ticket.service_request? || @ticket.alert?
  end

  def asset_presence
    unless Account.current.features_included?(FeatureConstants::CMDB)
      @errors.add(:assets, :require_feature, feature: :cmdb)
      return
    end
    if @assets.present?
      @permissible_assets = User.current.privilege?(:view_ci) ? Account.current.config_items.permissible(User.current).active.where(display_id: @assets).select(:id, :display_id, :name) : []
      asset_display_ids = @permissible_assets.map(&:display_id)
      invalid_assets = @assets.reject { |asset| asset_display_ids.include?(asset) }
    end
    self.cmdb_requests_attributes = { assets: @permissible_assets || [], delete_existing_assets: !new_record? } and return if invalid_assets.blank?
    @errors.add(:assets, :invalid_assets, assets: invalid_assets)
  end

  def itil_error(field, error)
    @errors.add(field, error.to_sym)
  end

  def validate_attachments
    local_attachments_size = compute_attachments_size
    @errors.add(:attachments, :invalid_attachments) and return unless local_attachments_size
    validate_attachment_size(local_attachments_size)
  end

  def validate_attachment_size(size)
    return unless size > AccountConstants.max_attachment_size_bytes
    @errors.add(:attachments, :invalid_size, current_size: size, max_size: AccountConstants.max_attachment_size_bytes)
  end

  def compute_attachments_size
    Account.current.attachments.standalone.find(@attachments).map(&:content_file_size).sum rescue nil
  end
end
