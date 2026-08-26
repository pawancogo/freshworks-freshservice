# frozen_string_literal: true
class Client < Workspace
  has_one :workspace_strategy, class_name: 'ClientWorkspaceStrategy', primary_key: :display_id, foreign_key: :workspace_id, dependent: :destroy, inverse_of: :workspace, autosave: true
  accepts_nested_attributes_for :workspace_strategy, update_only: true
  after_initialize :ensure_workspace_strategy
  attr_accessor :support_portal_id
  attr_accessor :set_support_portal_id_to_nil
  validates_associated :workspace_strategy
  validate :validate_deactivation, on: :update
  before_update :update_associations
  before_save :collect_model_changes_v2
  before_save :validate_support_portal
  after_save :update_support_portal_id
  validate_for_account :validate_archival_conditions, if: :archived?, mode: :msp
  validate_for_account :validate_single_portal_setting, mode: :msp

  has_fields flexifield_classes: %w[WorkspaceFormFieldData WorkspaceFormFieldTextData], form_id: 'workspace_form_id', foreign_key: :workspace_id, parent_class: 'Workspace'

  # Changing state to enum will generate these methods by default, do impact analysis and change in next release
  scope :archived, -> { where(state: ARCHIVED_STATE) }
  # can be cleaned up in favour of workspace_id conditions once fixtures are fixed
  scope :default_visibility, -> {
    where('template_type != ? and state = ?', WORKSPACE_GLOBAL_TEMPLATE, ACTIVE_STATE)
      .order_by(DEFAULT_ORDER, DEFAULT_ORDER_TYPE)
  }

  concerned_with :constants
  include ::Client::Constants

  after_commit :logout_user_session, on: [:create, :update]
  delegate :primary_contact, :primary_contact=, to: :workspace_strategy
  delegate :location, :location=, to: :workspace_strategy
  alias_method :default_client?, :default_workspace?

  # TODO: Remove this alias method once the client form is updated
  alias_method :email_domain, :email_domains
  alias_method :email_domain=, :email_domains=

  def human_display_id
    "CLI-#{display_id}"
  end

  def display_type
    'client'
  end

  def logout_user_session
    if state != ACTIVE_STATE
      SidekiqWorker.enqueue(LogoutUsersWorker, { workspace_id: id, event_type: EVENT_TYPE[:client_deactivated] })
    elsif removed_helpdesk_permissible_domains.present? || new_helpdesk_permissible_domains.present?
      SidekiqWorker.enqueue(LogoutUsersWorker, { workspace_id: id, event_type: EVENT_TYPE[:email_domains_updated] })
    end
  end

  # For global ws there is no Primary Contact Detail and Primary location Detail
  # So Skipping the validation at Model level
  def validate_required_fields?
    !global_workspace?
  end

  def set_flexifield_form_id
    flexifield.form_id = @custom_form.id
  end

  # Retrieves the custom form for the Client.
  # Caches the custom form in an instance variable to avoid repeated lookups.
  #
  # @return [WorkspaceForm] the custom form associated with the client
  def custom_form
    @custom_form ||= account.workspace_form_from_cache
  end

  # Retrieves the custom field aliases for the Client.
  # Caches the custom field aliases in an instance variable to avoid repeated lookups.
  #
  # @return [Array<String>] an array of custom field names
  def custom_field_aliases
    @custom_field_aliases ||= begin
                                custom_form.custom_fields.map(&:name)
                              end
  end

  def custom_field_hash_v2
    custom_form.custom_fields.each_with_object([]) do |cf, arr|
      arr.push({
                 name: cf.name,
                 column: cf.column_name,
                 label: cf.label,
                 value: cf.date_only? ? custom_field[cf.name]&.to_date : custom_field[cf.name],
                 type: cf.field_type.to_s.sub('custom_', ''),
                 api_name: cf.name[3..-1]
               })
    end
  end

  def custom_dropdown_fields
    custom_form.custom_fields
      .filter_map do |cf|
        if cf.field_type == :custom_dropdown
          {
            column: transform_column_name(cf.column_name),
            value: build_dropdown_values(cf)
          }
        end
      end
  end

  def custom_field_name_to_field
    @custom_field_name_to_field ||= begin
                                      custom_form.custom_fields.index_by(&:column_name)
                                    end
  end

  # Retrieves the custom fields for the Client.
  # Processes the custom fields and returns a hash with the field names as keys and their values.
  #
  # @return [Hash] a hash of custom field names and their values
  def custom_fields
    custom_field.each_with_object({}) { |(k, v), hash| hash[k[3..-1]] = v }
  end

  # Retrieves the template type for the Client in enumerated form.
  # Defaults to the IT template type if not already set.
  #
  # @return [Numeric] the numeric representation of template type for the Client
  def template_type
    self[:template_type] ||= Workspace::TEMPLATE_TYPE[:it]
  end

  def class_name_for_central
    self.class.superclass.name
  end

  def client_display_id
    display_id
  end

  def msp_client?
    display_id == ::Client::Constants::MSP_CLIENT_DISPLAY_ID
  end

  private

  # After the retention period (1 week), the client will be permanently deleted
  def retention_period
    CLIENT_RETENTION_PERIOD
  end

  # Updates the associations for the Client.
  # Saves the workspace strategy if it has been changed.
  # This is required especially when the workspace_strategy has got some changes but no changes to Client's fields.
  def update_associations
    workspace_strategy.save if workspace_strategy.changed?
  end

  # Ensures that the `workspace_strategy` is initialized.
  # When creating Client through console or other way, the `workspace_strategy` needs to be instantiated explicitly.
  def ensure_workspace_strategy
    self.workspace_strategy ||= ClientWorkspaceStrategy.new(workspace_id: display_id) if new_record?
  end

  # Handles missing methods for the Client.
  # Logs the missing method name and attempts to handle it through custom field methods,
  # primary contact, location, or location address fields.
  # This is required since the field names in the form are different from the actual field names in the database.
  # Without this method, validation form Formserv will fail for those fields that doesn't have data directly in the database.
  #
  # @param meth_name [Symbol] the name of the missing method
  # @param args [Array] the arguments passed to the missing method
  # @param block [Proc] the block passed to the missing method
  def method_missing(meth_name, *args, &block)
    Rails.logger.debug("Method missing for Client: #{meth_name}")
    return super if custom_field_method?(meth_name).present?

    method_str, setter = parse_method_name(meth_name)
    result = handle_default_field(method_str, setter, args)
    return result unless result == :unhandled

    result = handle_primary_contact(method_str, setter, args)
    return result unless result == :unhandled

    result = handle_location_field(method_str, setter, args)
    return result unless result == :unhandled

    result = handle_location_address_field(method_str, setter, args)
    return result unless result == :unhandled

    super
  end

  # Determines if the Client class responds to a given method.
  # Checks if the method name corresponds to a primary contact or location field.
  #
  # @param meth_name [Symbol] the name of the method
  # @param include_private [Boolean] whether to include private methods in the check
  # @return [Boolean] true if the method is handled, false otherwise
  def respond_to_missing?(meth_name, include_private = false)
    method_str = meth_name.to_s.chomp('=')
    return true if PRIMARY_CONTACT_FIELD_MAPPING.key?(method_str) || LOCATION_FIELD_MAPPING.key?(method_str) ||
      LOCATION_ADDRESS_FIELD_MAPPING.key?(method_str)

    super
  end

  # Checks if the method name matches the pattern for custom field methods.
  #
  # @param method_name [Symbol] the name of the method
  # @return [MatchData, nil] the match data if the method name matches the pattern, otherwise nil
  def custom_field_method?(method_name)
    /cf_([^=]*)(=?)/.match(method_name.to_s)
  end

  # Parses the method name to determine if it is a setter method.
  #
  # @param meth_name [Symbol] the name of the method
  # @return an array containing the method name without
  # the trailing '=' and a boolean indicating if it is a setter method
  def parse_method_name(meth_name)
    method_str = meth_name.to_s
    setter = method_str.end_with?('=')
    [method_str.chomp('='), setter]
  end

  def handle_default_field(method_str, setter, args)
    return :unhandled unless DEFAULT_FIELD_MAPPING.key?(method_str)

    if setter
      send("#{DEFAULT_FIELD_MAPPING[method_str]}=", args.first)
    else
      send("#{DEFAULT_FIELD_MAPPING[method_str]}")
    end
  end

  # Handles the primary contact field for the Client.
  # Checks if the method name corresponds to a primary contact field and either sets or gets the value.
  #
  # @param method_str [String] the name of the method without the trailing '='
  # @param setter [Boolean] whether the method is a setter
  # @param args [Array] the arguments passed to the method
  # @return [Object, Symbol, nil] the value of the primary contact field or :unhandled if the method is not a primary contact field
  def handle_primary_contact(method_str, setter, args)
    return :unhandled unless PRIMARY_CONTACT_FIELD_MAPPING.key?(method_str)

    if setter
      set_primary_contact(PRIMARY_CONTACT_FIELD_MAPPING[method_str], args.first)
    else
      primary_contact&.[](*PRIMARY_CONTACT_FIELD_MAPPING[method_str])
    end
  end

  # Handles the location field for the Client.
  # Checks if the method name corresponds to a location field and either sets or gets the value.
  #
  # @param method_str [String] the name of the method without the trailing '='
  # @param setter [Boolean] whether the method is a setter
  # @param args [Array] the arguments passed to the method
  # @return [Object, Symbol, nil] the value of the location field or :unhandled if the method is not a location field
  def handle_location_field(method_str, setter, args)
    return :unhandled unless LOCATION_FIELD_MAPPING.key?(method_str)

    if setter
      set_location_data(LOCATION_FIELD_MAPPING[method_str], args.first)
    else
      location&.[](*LOCATION_FIELD_MAPPING[method_str])
    end
  end

  # Handles the location address field for the Client.
  # Checks if the method name corresponds to a location address field and either sets or gets the value.
  #
  # @param method_str [String] the name of the method without the trailing '='
  # @param setter [Boolean] whether the method is a setter
  # @param args [Array] the arguments passed to the method
  # @return [Object, Symbol, nil] the value of the location address field or :unhandled if the method is not a location address field
  def handle_location_address_field(method_str, setter, args)
    return :unhandled unless LOCATION_ADDRESS_FIELD_MAPPING.key?(method_str)

    if setter
      set_location_address_data(LOCATION_ADDRESS_FIELD_MAPPING[method_str], args.first)
    else
      location&.address&.[](*LOCATION_ADDRESS_FIELD_MAPPING[method_str])
    end
  end

  # Sets the primary contact field for the Client.
  # Updates the primary contact with the given key-value pair.
  #
  # @param keys [Object] the key(s) to set in the primary contact
  # @param value [Object] the value to set for the given key(s)
  def set_primary_contact(keys, value)
    current = primary_contact || {}
    current[keys] = value
    self.primary_contact = current
  end

  # Sets the location data for the Client.
  # Updates the location with the given key-value pair.
  #
  # @param key [Object] the key to set in the location
  # @param value [Object] the value to set for the given key
  def set_location_data(key, value)
    current ||= location || Cmdb::Location.new
    current[key] = value
    self.location = current
  end

  # Sets the location address data for the Client.
  # Updates the location address with the given key-value pair.
  #
  # @param key [Object] the key to set in the location address
  # @param value [Object] the value to set for the given key
  def set_location_address_data(key, value)
    current_location = location || Cmdb::Location.new
    current_address = current_location.address || current_location.build_address
    current_address[key] = value
  end

  def collect_model_changes_v2
    @collected_model_changes ||= (
      begin
        @model_changes ||= {}
        super()
        fill_custom_field_changes if flexifield.changed? || flexifield_1.changed?
      rescue => e
        Rails.logger.error("Account: #{Account.current.id} Exception occurred while collecting model changes for central: #{e.message}") if e.present?
      end
      true
    )
  end

  def fill_custom_field_changes
    @central_changes[:custom_fields] = []
    @central_changes[:custom_dropdown_fields] = []
    process_flexifield_changes
    process_text_field_changes
  end

  def process_flexifield_changes
    flexifield.changes.except(:account_id, :workspace_form_id).each do |field_name, field_values|
      field = custom_field_name_to_field[field_name]
      old_value, current_value = extract_field_values(field, field_values)
      push_field_changes(field, old_value, current_value)
    end
  end

  def process_text_field_changes
    return unless flexifield_1.changed? && flexifield_1.changes[:blob].present?

    previous_blob = flexifield_1.changes[:blob].first || {}
    previous_blob = JSON.parse(previous_blob) if previous_blob.is_a?(String)
    current_blob = flexifield_1.changes[:blob].last

    current_blob.each do |text_field_name, value|
      next unless value_changed?(previous_blob[text_field_name], value)

      field = custom_field_name_to_field[text_field_name]
      push_field_changes(field, previous_blob[text_field_name], value)
    end
  end

  def extract_field_values(field, field_values)
    values = if field.field_type == :custom_dropdown
      fetch_choice_values(field, field_values)
    else
      [field_values.first, field_values.last]
    end
    values.map { |v| v || nil }
  end

  def value_changed?(old_value, new_value)
    (old_value.present? || new_value.present?) && (!new_value.eql? old_value)
  end

  def push_field_changes(field, old_value, current_value)
    @central_changes[:custom_fields].push({
                                            name: field.name,
                                            column: field.column_name,
                                            label: field.label,
                                            type: field.field_type.to_s.sub('custom_', ''),
                                            value: [old_value, current_value],
                                            api_name: field.name[3..-1]
                                          })
    @central_changes[:custom_dropdown_fields].push({
                                            column: transform_column_name(field.column_name),
                                            value: [old_value, current_value],
                                          })
  end

  def fetch_choice_values(field, choice_ids)
    choices_hash = field.choices.select { |choice| choice_ids.include?(choice.id.to_i) }.index_by { |choice| choice.id.to_i }
    choice_ids.map { |id| choices_hash[id]&.value }
  end

  def transform_column_name(column_name)
    if column_name.to_s.start_with?('cf_number')
      # Extract the last two digits and append them to 'cf_dropdown'
      suffix = column_name.to_s[-2..-1]  # Get the last two digits
      "cf_dropdown#{suffix}"
    else
      column_name
    end
  end

  def build_dropdown_values(field)
    # Get the current value for this field
    current_value = custom_field[field.name].to_i

    # Get the choice from lookup hash
    choices_hash = field.choices.index_by { |choice| choice.id.to_i }

    # Return the single value or nil if not found
    choices_hash[current_value]&.value || nil
  end

  def validate_archival_conditions
    return errors.add(:state, :default_msp_client_cannot_be_deleted) if default_client? || msp_client?
    errors.add(:state, :client_cannot_be_deleted) if changes.key?('state') && changes['state'][0] != Workspace::WORKSPACE_STATE[:inactive]
  end

  def validate_deactivation
    return unless state_changed? && inactive?

    errors.add(:state, :invalid_client_deactivation) if default_workspace? || msp_client?
  end

  class << self
    delegate :portal, to: :msp_client, prefix: true

    def allowed_states
      [Workspace::WORKSPACE_STATE[:active], Workspace::WORKSPACE_STATE[:archived], Workspace::WORKSPACE_STATE[:inactive]].freeze
    end

    def msp_client
      find_by(display_id: ::Client::Constants::MSP_CLIENT_DISPLAY_ID)
    end
  end

  def validate_support_portal
    return unless support_portal_id.present? || !!set_support_portal_id_to_nil
    return if portal_setting.blank?
    portals_count = WorkspaceSharedSetting.where(setting_id: portal_setting.setting_id).count
    return unless portals_count == 1 && portal.main_portal?
    errors.add(:support_portal_id, 'Cannot delete a dedicated portal!', code: :dedicated_default_portal_cannot_be_deleted)
    throw(:abort)
  end

  # MSP: Ensure a client can only have one portal setting
  def validate_single_portal_setting
    return if portal_settings.count <= 1
    errors.add(:base, 'MSP clients can only have one portal setting')
  end

  def update_support_portal_id
    return unless support_portal_id.present? || !!set_support_portal_id_to_nil
    if portal_setting.present?
      portals_count = portal.workspaces.count
      current_portal = portal
      unmap_workspace_from_old_portal
      portal_setting.destroy
      current_portal.destroy if portals_count == 1 && !current_portal.main_portal?
    end
    create_portal_association(support_portal_id) if support_portal_id.present?
  end

  def unmap_workspace_from_old_portal
    old_portal = Account.current.portals.find_by(id: portal_setting.setting_id)
    old_portal.unmap_product_workspace_ids = [id]
    old_portal.freshid_portal_api('update') if old_portal.freshid_phase3_check? && old_portal.update_freshid_check?
  end

  def create_portal_association(support_portal_id)
    workspace_setting = create_portal_setting(setting_id: support_portal_id, created_by: User.current.id)

    map_workspace_to_portal && return if workspace_setting.persisted?
    errors.add(:support_portal_id, "Unable to save portal  #{workspace_setting.errors.full_messages.join(', ')}")
  end

  def map_workspace_to_portal
    portal = Account.current.portals.find_by(id: portal_setting.setting_id)
    portal.map_product_workspace_ids = [id]
    portal.freshid_portal_api('update') if portal.freshid_phase3_check? && portal.update_freshid_check?
  end
end
