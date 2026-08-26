class Ticket::TicketValidation < ApiValidation
  include Itil::AttachmentValidation
  include WorkloadFieldsValidation
  include ParserUtil
  include ::Ticket::MspTicketValidation

  MANDATORY_FIELD_ARRAY = [:requester_id, :phone, :email].freeze
  MANDATORY_FIELD_STRING = MANDATORY_FIELD_ARRAY.join(', ').freeze
  CHECK_PARAMS_SET_FIELDS = ( MANDATORY_FIELD_ARRAY.map(&:to_s) +
                              %w(fr_due_by due_by subject description department
                              custom_fields category sub_category item_category)
                            ).freeze

  attr_accessor :id, :cc_emails, :description, :due_by, :email_config_id,
                :fr_due_by, :group, :priority, :email, :phone, :ticket_fields,
                :requester_id, :name, :agent, :source, :status, :status_ids,
                :subject, :ticket_type, :tags, :custom_fields,
                :attachments, :request_params, :item, :statuses, :category, :sub_category, :item_category, :department, :associate_problem_id, :assets, :impacted_services,
                :problem, :change_initiating_ticket, :change_initiated_by_ticket, :changes_initiated_by_ticket , :changes_initiating_ticket,
                :requested_for_id, :requested_for_email, :attachment_ids, :cloud_attachments, :shared_attachments, :workspace, :workspace_ids, :bypass_mandatory,
                :created_at, :updated_at, :resolved_at, :closed_at
                

  alias_attribute :type, :ticket_type
  alias_attribute :group_id, :group
  alias_attribute :department_id, :department
  alias_attribute :responder_id, :agent
  alias_attribute :workspace_id, :workspace

  validates! :description, default_field: {
    required_fields: proc { |x| x.required_default_fields },
    field_validations: proc { |x| x.default_field_validations }
  }, unless: :utf8_error_message?
  #  bypass_mandatory field validation
  validates :bypass_mandatory, data_type: { rules: 'Boolean', force_allow_string: true, allow_nil: true }

  validates_for_account :workspace, default_field: {
    required_fields: proc(&:required_default_fields),
    field_validations: proc(&:default_field_validations)
  }, if: :create_or_update?, mode: :itsm
  validates :ticket_type, :status, :subject, :priority, :department, :agent, :group, default_field:                              {
                                required_fields: proc { |x| x.required_default_fields },
                                field_validations: proc { |x| x.default_field_validations }
                              }, if: :create_or_update?

  validates :requester_id, :requested_for_id, :email_config_id, custom_numericality: { only_integer: true, greater_than: 0, allow_nil: true, ignore_string: :allow_string_param  }

  validate :requester_detail_missing, if: -> { create_or_update? && requester_id_mandatory? }
  validates :requester_id, required: { allow_nil: false, message: :fill_a_mandatory_field, message_options: { field_names: 'requester_id, phone, email' } }, if: :requester_id_mandatory? # No
  validate :requested_for_detail_missing, if: :requester_for_id_mandatory?
  validates :name, required: { allow_nil: false, message: :phone_mandatory }, if: :name_required?  # No
  validates :name, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING }

  # Due by and First response due by validations
  # Both should not be present in params if status is closed or resolved
  validates :fr_due_by, custom_absence: { allow_nil: true, message: :cannot_set_due_by_fields }, if: :disallow_fr_due_by?
  validates :due_by, custom_absence: { allow_nil: true, message: :cannot_set_due_by_fields }, if: :disallow_due_by?
  # Either both should be present or both should be absent, cannot send one of them in params.
  validates :due_by, required: { message: :due_by_validation }, if: -> { fr_due_by && errors[:fr_due_by].blank? }
  validates :fr_due_by, required: { message: :fr_due_by_validation }, if: -> { due_by && errors[:due_by].blank? }
  # Both should be a valid datetime
  validates :due_by, :fr_due_by, date_time: { allow_nil: true }
  # Both should be greater than created_at
  validate :due_by_gt_created_at, if: -> { @due_by_set && due_by && errors[:due_by].blank? }
  validate :fr_due_gt_created_at, if: -> { @fr_due_by_set && fr_due_by && errors[:fr_due_by].blank? }

  # Attachment validations
  validates :attachments, required: true, if: -> { request_params.key? :attachments } # for attachments empty array scenario
  validates :attachment_ids, data_type: { rules: Array, allow_nil: false }
  validates :cloud_attachments, data_type: { rules: Array }, allow_nil: false, array: { data_type: { rules: Hash } }
  validate :validate_attachment_ids, if: -> { attachment_ids.present? && errors[:attachment_ids].blank? }
  validates :shared_attachments, data_type: { rules: Array, allow_nil: false }, if: :private_api?
  validate :validate_shared_attachments, if: -> { private_api? && shared_attachments.present? && errors[:shared_attachments].blank? }

  # Email related validations
  validates :email, :requested_for_email, data_type: { rules: String, allow_nil: true }
  validates :email, :requested_for_email, custom_format: { with: ApiConstants::EMAIL_VALIDATOR, accepted: :'valid email address', allow_nil: true }
  validates :email, :requested_for_email, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING }
  validates :cc_emails, data_type: { rules: Array }, on: :create
  validates :cc_emails, data_type: { rules: Array, allow_nil: true }, on: :update
  validates :cc_emails, array: { custom_format: { with: ApiConstants::EMAIL_VALIDATOR, allow_nil: true, accepted: :'valid email address' } }

  validates :cc_emails, custom_length: { maximum: -> { ::Ticket::ApiTicketConstants.max_email_count }, message_options: { element_type: :values } }

  # Tags validations
  validates :tags, data_type: { rules: Array }, allow_nil: true, array: { data_type: { rules: String }, custom_length: { maximum: ApiConstants::TAG_MAX_LENGTH_STRING } }

  # Custom fields validations
  validates :custom_fields, data_type: { rules: Hash }
  validates :custom_fields, custom_field: { custom_fields:
                              {
                                validatable_custom_fields: proc { |x| ::Ticket::TicketsValidationHelper.custom_non_dropdown_fields(x) },
                                required_based_on_status: proc { |x| x.required_based_on_status? },
                                required_attribute: proc { |x| x.required_field? },
                                ignore_string: :allow_string_param,
                                section_field_mapping: proc { ::Ticket::TicketsValidationHelper.section_field_parent_field_mapping },
                                validate_custom_paragraph_size: true
                              }
                           }, if: :agent_scope_only?
  validates :phone, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING }

  validates :category, data_type: { rules: String, allow_nil: true }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING }
  validates :sub_category, data_type: { rules: String, allow_nil: true }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING }
  validates :item_category, data_type: { rules: String, allow_nil: true }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING }
  validates :department, numericality: { greater_than: 0, only_integer: true, allow_nil: true }
  validates :associate_problem_id, numericality: { greater_than: 0, only_integer: true, allow_nil: true }
  validates :assets, data_type: { rules: Array }, allow_nil: true, array: { data_type: { rules: Hash } }
  validate :validate_asset_body, if: -> { @assets.present? && errors[:assets].blank? }
  validates :impacted_services, data_type: { rules: Array }, allow_nil: true, array: { data_type: { rules: Hash } }
  validate :validate_impacted_services_body, if: -> { @impacted_services.present? && errors[:impacted_services].blank? }
  validates :problem, data_type: { rules: Hash, allow_nil: true }
  validate :validate_problem_id, if: -> { @problem.present? && errors[:problem].blank? }
  validates :change_initiating_ticket, data_type: { rules: Hash, allow_nil: true }
  validate :validate_change_cause_id, if: -> { @change_cause.present? && errors[:change_initiating_ticket].blank? }
  validates :change_initiated_by_ticket, data_type: { rules: Hash, allow_nil: true }
  validate :validate_change_id, if: -> { @change.present? && errors[:change_initiated_by_ticket].blank? }
  validates :changes_initiating_ticket, data_type: { rules: Hash , allow_nil: true}
  validate :validate_change_causes_ids, if: -> { @change_causes.present? && errors[:changes_initiating_ticket].blank? }
  validates :changes_initiated_by_ticket, data_type: { rules: Hash , allow_nil: true}
  validate :validate_changes_ids, if: -> { @changes.present? && errors[:changes_initiated_by_ticket].blank? }
  validate :validate_date_attributes
  validate :validate_ws_id
  validate :validate_ci_ids, if: -> { @request_params.dig(:device42_cmdb_requests_attributes).present? }

  def initialize(request_params, item, allow_string_param = false)
    @request_params = request_params
    @bypass_mandatory = request_params['bypass_mandatory']
    @status_ids = request_params[:statuses].map(&:status_id)
    @source_ids = request_params[:source_ids]
    super(request_params, item, allow_string_param)
    @description = item.description_html if !request_params.key?(:description) && item
    @fr_due_by ||= item.try(:frDueBy).try(:iso8601) if item
    @due_by ||= item.try(:due_by).try(:iso8601) if item
    #Fixing this for dept_id but this entire function code can/should be factorized when we have the time to test it.
    @department ||= item.department_id if item 
    @item = item
    @assets = request_params[:assets]
    @problem = request_params[:problem]
    @change_cause = request_params[:change_initiating_ticket]
    @change = request_params[:change_initiated_by_ticket]
    @change_causes = request_params[:changes_initiating_ticket]
    @changes = request_params[:changes_initiated_by_ticket]
    if private_api?
      @email = extract_email(@email) if @email
      @requested_for_email = extract_email(@requested_for_email) if @requested_for_email
      @cc_emails = @cc_emails.map { |email| extract_email(email) } if @cc_emails
    end
    @workspace_ids = Account.current.workspaces_from_cache_by_display_ids.keys
    # during create ticket with attachments via public api, as content type is multipart/form-data
    # workspace_id comes as string. hence, we convert the type to integer commonly here instead of type casting wherever needed.
    # Only set workspace during ticket creation; for updates, workspace_id from item is already integer.
    @workspace = request_params[:workspace_id].to_i if item.blank? && request_params[:workspace_id].present?
    Thread.current[:api_validation] = true
    fill_custom_fields(request_params, item.custom_field_via_cache) if item && item.custom_field_via_cache.present?
    Thread.current[:api_validation] = nil
  end

  def validate_ws_id
    return unless validation_context.eql?(:update)
    errors.add(:workspace_id, I18n.t('validation.invalid_ws_params', module: "Ticket")) unless item.workspace_id == workspace_id
  end

  def validate_ci_ids
    ci_params = @request_params[:device42_cmdb_requests_attributes]
    result = Itam::Services::Cmdb::EntitiesValidator.new.validate(ci_params.merge(action: validation_context.to_s), validation_context)
    unless result.valid
      errors.add(:ci_ids, result.errors)
      @request_params.delete(:device42_cmdb_requests_attributes)
      return
    end
    @request_params[:device42_cmdb_requests_attributes] = result.normalized_ids
  end

  def requester_detail_missing
    field = MANDATORY_FIELD_ARRAY.detect { |x| instance_variable_defined?("@#{x}_set") }
    field ? error_options[field] = { code: :invalid_value } : field = :requester_id
    errors.add(field, :fill_a_mandatory_field, field_names: MANDATORY_FIELD_STRING)
  end

  def requested_for_detail_missing
    errors.add(:requested_for_id, :fill_a_mandatory_field, field_names: Ticket::ApiTicketConstants::SR_REQUESTED_FOR_FIELDS.join(','))
  end

  def requester_id_mandatory? # requester_id is must if any one of email/twitter_id/fb_profile_id/phone is not given.
    MANDATORY_FIELD_ARRAY.all? { |x| send(x).blank? && errors[x].blank? }
  end

  def requester_for_id_mandatory?
    (request_params.key?(:requested_for_id) || request_params.key?(:requested_for_email)) && TicketConstants.request_ticket_type?(ticket_type) && ::Ticket::ApiTicketConstants::SR_REQUESTED_FOR_FIELDS.all? { |x| send(x).blank? && errors[x].blank? }
  end

  def name_required? # Name mandatory if phone number of a non existent contact is given. so that the contact will get on ticket callbacks.
    email.blank? && phone.present? && requester_id.blank?
  end

  def due_by_gt_created_at
    errors.add(:due_by, :gt_created_and_now) if due_by < (@item.try(:created_at) || Time.zone.now)
  end

  def fr_due_gt_created_at
    errors.add(:fr_due_by, :gt_created_and_now) if fr_due_by < (@item.try(:created_at) || Time.zone.now)
  end

  def required_based_on_status?
    !bypass_mandatory_fields_check? && status.respond_to?(:to_i) && [::Ticket::ApiTicketConstants::CLOSED, ::Ticket::ApiTicketConstants::RESOLVED].include?(status.to_i)
  end

  # due_by and fr_due_by should not be allowed if status is closed or resolved for consistency with Web.
  def disallow_due_by?
    request_params[:due_by] && disallowed_status?
  end

  def disallow_fr_due_by?
    request_params[:fr_due_by] && disallowed_status?
  end

  def disallowed_status?
    errors[:status].blank? && statuses.detect { |x| x.status_id == status.to_i }.stop_sla_timer
  end

  def attributes_to_be_stripped
    strip_attribute = Ticket::ApiTicketConstants::ATTRIBUTES_TO_BE_STRIPPED
    strip_attribute = strip_attribute - Ticket::ApiTicketConstants::HASH_FIELDS if ember_create?
    strip_attribute
  end

  def required_default_fields
    return [] if bypass_mandatory_fields_check?
    closure_status = required_based_on_status?
    ticket_fields.select { |x| x.default && (x.required || (x.required_for_closure && closure_status)) }
  end

  def create_or_update?
    [:create, :update].include?(validation_context)
  end

  def default_field_validations
    default_fields = {
      status: { custom_inclusion: { in: proc { |x| x.status_ids }, ignore_string: :allow_string_param, detect_type: true } },
      source: { custom_inclusion: { in: proc { |x| x.source_ids }, ignore_string: :allow_string_param, detect_type: true } },  
      priority: { custom_inclusion: { in: ::Ticket::ApiTicketConstants::PRIORITIES, ignore_string: :allow_string_param, detect_type: true } },
      ticket_type: { custom_inclusion: { in: proc { ::Ticket::TicketsValidationHelper.ticket_type_values( @ember_create_api, workspace) } } },
      group: { custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param } },
      agent: { custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param } },
      subject: { data_type: { rules: String }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING } },
      department: { custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param }}
    }
    default_fields[:workspace] = { custom_inclusion: { in: proc { |x| x.workspace_ids }, ignore_string: :allow_string_param, detect_type: true } }
    default_fields
  end

  def validate_asset_body
    valid_asset?
  end

  def validate_impacted_services_body
    valid_asset?(key: :impacted_services)
  end

  def valid_asset?(key: :assets)
    asset_ids = instance_variable_get("@#{key}").map { |asset| asset[:display_id] }.compact
    errors.add(key, :"invalid_#{key}_body") and return if asset_ids.blank?
    errors.add(key, :"invalid_#{key}_body") unless asset_ids.all? { |display_id| display_id.is_a?(Integer) || display_id.is_a?(String) }
  end

  def validate_problem_id
    errors.add(:problem, :invalid_type) unless @problem['display_id']&.is_a?(Integer) && @problem['display_id'] > 0
  end

  def validate_change_cause_id
    errors.add(:change_initiating_ticket, :invalid_type) unless @change_cause[:display_id]&.is_a?(Integer) && @change_cause[:display_id] > 0
  end

  def validate_change_id
    errors.add(:change_initiated_by_ticket, :invalid_type) unless @change[:display_id]&.is_a?(Integer) && @change[:display_id] > 0
  end

  def validate_change_causes_ids
    errors.add(:changes_initiating_ticket, :invalid_type_array) and return unless @change_causes[:display_id]&.is_a?(Array)
    errors.add(:changes_initiating_ticket, :changes_array_invalid_size) and return unless @change_causes[:display_id].size <= 30
  end

  def validate_changes_ids
    errors.add(:changes_initiated_by_ticket, :invalid_type_array) and return unless @changes[:display_id]&.is_a?(Array)
    errors.add(:changes_initiated_by_ticket, :changes_array_invalid_size) and return unless @changes[:display_id].size <= 30
  end

  def validate_attachment_ids
    attachment_ids.each do |id|
      errors.add(:attachment_ids, :invalid_type) and return unless (id.to_i)&.is_a?(Integer)
    end
    attachments = Account.current.attachments.select([:id, :attachable_id]).find(attachment_ids) rescue nil
    errors.add(:attachment_ids, :invalid_attachment_ids) and return unless attachments
    attachments.each do |obj|
      errors.add(:attachment_ids, :invalid_attachment_ids) and return if obj.attachable_id.present? && obj.attachable_id != @item.id
    end
  end

  def bypass_mandatory_fields_check?
    request_params['bypass_mandatory'].to_bool if errors[:bypass_mandatory].empty? && CommonConstants::CHECK_BOX_VAL.include?(request_params['bypass_mandatory'].to_s.strip.downcase)
  end

  def required_field?
    bypass_mandatory_fields_check? ? false : :required
  end

  private

  def agent_scope_only?
    true
  end

  def ember_create?
    @ember_create ||= @ember_create_api.present? && @ember_create_api
  end

  def ember_or_native_mobile_create?
    @ember_or_native_mobile_create ||= @ember_or_native_mobile_api.present? && @ember_or_native_mobile_api
  end

  def validate_attachment_private?
    ember_or_native_mobile_create?
  end
  alias_method :validate_attachment_size?, :validate_attachment_private?

  def validate_attachment_public?
    !private_api? || (private_api? && !ember_or_native_mobile_create?)
  end

  def utf8_error_message?
    utf8_invalid_sequences
    errors[:utf8_invalid_sequences].present?
  end

  def utf8_invalid_sequences
     utf8_seq_obj = Utils::Utf8::SequenceValidation.new(description: description, return_error_string: "invalid byte sequence in description")
     errors.add(:utf8_invalid_sequences, utf8_seq_obj.error) unless utf8_seq_obj.validate?
  end

  def validate_date_attributes
    date_columns = {
      created_at: created_at,
      updated_at: updated_at,
      resolved_at: resolved_at,
      closed_at: closed_at
    }
    return if !date_columns.values.any?
    date_columns.each do |field, value|
      next unless value
      invalid_msg = populate_invalid_msg(field, value)
      next if invalid_msg.blank?
      errors.add(field, :invalid_date_fields, "invalid_field": field, "error_msg": invalid_msg)
    end
  end

  def populate_invalid_msg(field, value)
    if invalid_timestamp?(value)
      'invalid timestamp'
    elsif greater_than_current_time?(field, value)
      '> Current time'
    elsif greater_than_updated_at?(field, value)
      '> Updated-time'
    elsif less_than_created_at?(field, value)
      '< Created-time'
    end
  end

  def greater_than_current_time?(field, value)
    value > Time.zone.now
  end

  def greater_than_updated_at?(field, value)
    updated_at and value > updated_at
  end

  def less_than_created_at?(field, value)
    created_at and value < created_at
  end

  def invalid_timestamp?(timestamp)
    begin
      Time.parse(timestamp).utc
      false
    rescue ArgumentError
      true
    end
  end
end
