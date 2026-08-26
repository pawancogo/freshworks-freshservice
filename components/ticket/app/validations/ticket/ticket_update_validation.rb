# frozen_string_literal: true
class Ticket::TicketUpdateValidation < ApiValidation
  include ParserUtil
  include ::Ticket::MspTicketValidation

  MANDATORY_FIELD_ARRAY = [:requester_id, :phone, :email].freeze
  MANDATORY_FIELD_STRING = MANDATORY_FIELD_ARRAY.join(', ').freeze
  CHECK_PARAMS_SET_FIELDS = ( MANDATORY_FIELD_ARRAY.map(&:to_s) +
                              %w(fr_due_by due_by)
                            ).freeze

  attr_accessor :subject, :description, :requester, :priority, :source, :source_ids, :status, :status_ids, :type, :urgency, :impact, :group, :agent, :department, :category,
                :sub_category, :item_category, :custom_fields, :tags, :due_by, :fr_due_by, :attachments, :cloud_attachments, :ticket_fields, :ticket_type,
                :request_params, :requester_id, :email, :requested_for_id, :requested_for_email, :statuses, :disable_notification, :current_context, :workspace_id

  alias_attribute :type, :ticket_type
  alias_attribute :group_id, :group
  alias_attribute :department_id, :department
  alias_attribute :responder_id, :agent

  # default fields validations
  validates :description, :ticket_type, :status, :source, :subject, :priority, :department, :agent, :group, :category, :sub_category, :item_category, :urgency, default_field:
                            {
                              required_fields: proc { |x| x.required_default_fields },
                              field_validations: proc { |x| x.default_field_validations }
                            }

  # requester & requested_for validations
  validates :requester_id, :requested_for_id, custom_numericality: { only_integer: true, greater_than: 0, allow_nil: true, ignore_string: :allow_string_param  }
  validates :disable_notification, data_type: { rules: 'Boolean' }
  validate :requester_detail_missing, if: :requester_id_mandatory?
  validates :requester_id, required: { allow_nil: false, message: :fill_a_mandatory_field, message_options: { field_names: 'requester_id, phone, email' } }, if: :requester_id_mandatory? # No

  validates :email, :requested_for_email, data_type: { rules: String, allow_nil: true }
  validates :email, :requested_for_email, custom_format: { with: ApiConstants::EMAIL_VALIDATOR, accepted: :'valid email address', allow_nil: true }
  validates :email, :requested_for_email, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING }

  # Custom fields validations
  validates :custom_fields, custom_field: { custom_fields:
                              {
                                validatable_custom_fields: proc { |x| x.custom_fields_to_validate },
                                required_based_on_status: proc { |x| x.closure_status? },
                                validate_custom_paragraph_size: true,
                                ignore_string: :allow_string_param                              } }
  # Tags validations
  validates :tags, data_type: { rules: Array }, allow_nil: true, array: { data_type: { rules: String }, custom_length: { maximum: ApiConstants::TAG_MAX_LENGTH_STRING } }

  # dueBy validations
  validates :due_by, custom_absence: { allow_nil: true, message: :cannot_set_due_by_fields }, if: :disallow_due_by?
  # Either both should be present or both should be absent
  validates :due_by, required: { message: :due_by_validation }, if: -> { errors.blank? && @due_by_set && fr_due_by && errors[:fr_due_by].blank? }
  validates :fr_due_by, required: { message: :fr_due_by_validation }, if: -> { errors.blank? && @due_by_set && due_by && errors[:due_by].blank? }

  validates :due_by, date_time: { allow_nil: true }, if: -> { errors.blank? && @due_by_set }

  validate :due_by_gt_created_at, if: -> { errors.blank? && @due_by_set && due_by && errors[:due_by].blank? }

  # Attachment validations
  validates :attachments, data_type: { rules: Array, allow_nil: false }, array: { data_type: { rules: Integer } }
  validates :cloud_attachments, data_type: { rules: Array }, allow_nil: false, array: { data_type: { rules: Hash } }
  validate :validate_attachments, if: -> { attachments.present? && errors[:attachments].blank? }
  validate :validate_cloud_attachments, if: -> { cloud_attachments.present? && errors[:cloud_attachments].blank? }

  def initialize(request_params, item, allow_string_param = false)
    @request_params = request_params
    @status_ids = request_params[:statuses].map(&:status_id) if request_params.key?(:statuses)
    @source_ids = request_params[:source_ids]
    super(request_params, item, allow_string_param)
    if private_api?
      @email = extract_email(@email) if @email
      @requested_for_email = extract_email(@requested_for_email) if @requested_for_email
    end
    if item
      @fr_due_by ||= item.try(:frDueBy).try(:iso8601)
      @due_by ||= item.try(:due_by).try(:iso8601)
      @department ||= item.department_id
      @description = item.description_html if !request_params.key?(:description)
    end
    @item = item
    fill_custom_fields(request_params, item.custom_field_via_cache) if item && item.custom_field_via_cache.present?
  end

  def fill_custom_fields(request_params, custom_fields)
    validate_section_field_params(request_params, custom_fields)
    super(request_params, custom_fields)
  end

  def validate_section_field_params(request_params, custom_fields)
    # nullification of unopted section fields
    current_context.active_ticket_fields_from_cache.select(&:has_section?).each do |field|
      field_name = field.name
      @section_fields ||= Ticket::TicketsValidationHelper.section_field_parent_field_mapping
      if request_params['custom_fields'] && request_params['custom_fields'].key?(field_name) && (request_params['custom_fields'][field_name].nil? || !custom_fields[field_name].eql?(request_params['custom_fields'][field_name]))
        sec_field_ids = @section_fields.each_with_object([]) { |(k, v), arr| arr << k if v.keys[0].eql?(field_name) && !v.values[0].include?(request_params['custom_fields'][field_name]) }
        next if sec_field_ids.empty?# followed this approach to reduce queries to section related tables
        current_context.active_ticket_fields_only.includes(:nested_ticket_fields).where(id: sec_field_ids).where("field_type != 'custom_content'").each do |f|
          request_params['custom_fields'][f.name] = nil
          f.nested_ticket_fields.each { |nf| request_params['custom_fields'][nf.name] = nil } if f.field_type.eql?('nested_field')
        end
      end
    end
  end

  # default fields validations
  def required_default_fields
    default_fields_to_validate.select { |x| x.default && (x.required || (x.required_for_closure && closure_status?)) }
  end

  def closure_status?
    status.respond_to?(:to_i) && [::Ticket::ApiTicketConstants::CLOSED, ::Ticket::ApiTicketConstants::RESOLVED].include?(status.to_i)
  end

  def default_field_validations
    {
      status: { custom_inclusion: { in: proc { |x| x.status_ids }, ignore_string: :allow_string_param, detect_type: true } },
      source: { custom_inclusion: { in: proc { |x| x.source_ids }, ignore_string: :allow_string_param, detect_type: true } },
      priority: { custom_inclusion: { in: ::Ticket::ApiTicketConstants::PRIORITIES, ignore_string: :allow_string_param, detect_type: true } },
      urgency: { custom_inclusion: { in: ::Ticket::ApiTicketConstants::URGENCIES, ignore_string: :allow_string_param, detect_type: true } },
      ticket_type: { custom_inclusion: { in: proc { ::Ticket::TicketsValidationHelper.ticket_type_values( true, workspace_id) } } },
      group: { custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param } },
      agent: { custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param } },
      subject: { data_type: { rules: String }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING } },
      description: { data_type: { rules: String } },
      department: { custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param }},
      category: { data_type: { rules: String, allow_nil: true }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING } },
      sub_category: { data_type: { rules: String, allow_nil: true }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING } },
      item_category: { data_type: { rules: String, allow_nil: true }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING } }
    }.slice(*default_fields_to_validate.collect { |x| x.name.to_sym })
  end

  def default_fields_to_validate
    @default_fields_to_validate ||= ticket_fields.select { |x| x.default && validate_field?(x) }
  end

  # Legacy support, For SR tickets description field is not mandatory to validate
  def skip_mandatory_fields?(field_type)
    field_type.eql?('default_description') && service_request?
  end

  def service_request?
    @service_request_ticket ||= @item && @item.service_request?
  end

  def validate_field?(field)
    request_params.key?(::Ticket::ApiTicketConstants::FIELD_MAPPINGS[field.name.to_sym] || field.name.to_sym) || validate_closure_field?(field)
  end

  def validate_closure_field?(field)
    field.required_for_closure && request_params.key?(:status) && closure_status? && !skip_mandatory_fields?(field.field_type)
  end

  # custom_field_validations
  def custom_fields_to_validate
    ::Ticket::TicketsValidationHelper.custom_non_dropdown_fields(self).select { |x| x.required_for_closure && request_params.key?(:status) && closure_status? }
  end

  # due_by validations
  def disallow_due_by?
    errors.blank? && request_params[:due_by] && disallowed_status?
  end

  def disallowed_status?
    errors[:status].blank? && statuses.detect { |x| x.status_id == status.to_i }.stop_sla_timer
  end

  def due_by_gt_created_at
    errors.add(:due_by, :gt_created_and_now) if due_by < (@item.try(:created_at) || Time.zone.now)
  end

  # attachment validations
  def validate_attachments
    attachments = Account.current.attachments.select([:id, :attachable_id]).find(@attachments) rescue nil
    errors.add(:attachments, :invalid_attachment_ids) and return unless attachments
    attachments.each do |obj|
      errors.add(:attachments, :invalid_attachment_ids) and return if obj.attachable_id.present? && obj.attachable_id != @item.id
    end
  end

  def validate_cloud_attachments
    cloud_attachments.each do |cloud_file_hash|
      errors.add(:cloud_attachments, :invalid_fields) and return if ((cloud_file_hash.keys)&.size != 3) || ((ApiConstants::CLOUD_ATTACHMENT_FIELDS - cloud_file_hash.keys).present?)
      errors.add(:cloud_attachments, :invalid_provider) and return unless Integrations::Constants::CLOUD_APPS.include?((cloud_file_hash[:provider])&.to_sym)
    end
  end

  # requester validation
  def requester_detail_missing
    field = MANDATORY_FIELD_ARRAY.detect { |x| instance_variable_defined?("@#{x}_set") }
    field ? error_options[field] = { code: :invalid_value } : field = :requester_id
    errors.add(field, :fill_a_mandatory_field, field_names: MANDATORY_FIELD_STRING)
  end

  def requester_id_mandatory? # requester_id is must if any one of email/twitter_id/fb_profile_id/phone is not given.
    MANDATORY_FIELD_ARRAY.all? { |x| send(x).blank? && errors[x].blank? }
  end
end
