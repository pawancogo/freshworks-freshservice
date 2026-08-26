#frozen_string_literal: true
class Catalog::RequestItemsValidation < ApiValidation
  include Catalog::AttachmentValidation
  include Catalog::ItemApiMethods
  include ApiRequestedItemsHelper
  include BusinessRules::Helper::RequestedItemFieldHelper
  include LookupFields::HandlerMethods
  include ParserUtil
  include BusinessRules::ModelHelper
  include Catalog::MspRequestedItemsValidation

  attr_accessor :quantity, :email, :requested_for, :attachments, :cc_emails, :cloud_attachments, :location_id, :from_date, :to_date, :avail_asset, :subject, :workspace_id, :requested_for_id, :requester
  attr_reader :item, :item_custom_fields, :child_items, :child_custom_fields, :field_param_name, :item_field_name_error, :missing_mand_item_disp_ids, :description, :custom_field_attachments

  validate :validate_params
  validates :quantity, custom_numericality: {only_integer: true, greater_than: 0, less_than: Cmdb::CmdbConstants::MAX_INT_VAL, allow_nil: false, force_allow_string: true}
  validates :email, :requested_for, data_type: {rules: String, allow_nil: true}
  validates :email, :requested_for, custom_format: {with: ApiConstants::EMAIL_VALIDATOR, accepted: :'valid email address', allow_nil: true}
  validates :email, :requested_for, custom_length: {maximum: ApiConstants::MAX_LENGTH_STRING}
  validates :avail_asset, custom_numericality: { only_integer: true, greater_than: 0, allow_nil: false }, if: -> { @loaned }
  validates :from_date, :to_date, required: true, date_time: { allow_nil: false }, if: -> { @loaned }
  validates :from_date, :to_date, absence: true, unless: -> { @loaned }
  validates :location_id, custom_numericality: { only_integer: true, greater_than: 0, allow_nil: false }, if: -> { @loaned }
  validate :validate_requested_for
  validate :utf8_invalid_sequences, if: -> { current_account.service_request_description? }
  validate :parent_field_type
  validate :child_item
  validate :child_field_type
  validate :nested_child, if: -> { @parent_ticket }
  validate :minor_ticket, if: -> { @parent_ticket }
  validate :active_approvals, if: -> { @parent_ticket }
  validate :from_and_to_date_value, if: -> { @loaned && errors[:from_date].blank? && errors[:to_date].blank? }
  validate :location_value, if: -> { location_id.present? && errors[:location_id].blank? && @loaned }
  validate :avail_asset_value, if: -> { !Account.current.itam_powered_from_device42? && avail_asset.present? && errors[:avail_asset].blank? && @loaned }
  validates :cc_emails, data_type: { rules: Array }, array: { custom_format: { with: ApiConstants::EMAIL_VALIDATOR, allow_nil: true, accepted: :'valid email address' } }
  validates :cc_emails, custom_length: { maximum: -> { Ticket::ApiTicketConstants.max_email_count }, message_options: { element_type: :values } }
  validates :subject, data_type: { rules: String }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING }, unless: -> { private_api? }
  validate_for_account :validate_workspace_id, mode: :msp
  validate :custom_fields_validation, if: -> { Account.current.service_catalog_custom_validation? }

  def initialize(request_params, item, requester, allow_string_param = false, parent_ticket = nil, options = {})
    @requester = requester
    @item = item
    @service_request = nil
    @params = request_params
    @item_field_name_error = {}
    @missing_mand_item_disp_ids = []
    @params["child_items"] ||= []
    @field_param_name ||= {}
    @custom_field_attachments ||= {}
    @parent_ticket = parent_ticket
    @loaned = @item.loaned?
    self.skip_hash_params_for_parameters = ['custom_fields']
    super(request_params, nil, allow_string_param)
    @journey_validator = options[:journey_validator]
    return unless private_api?
    @email = extract_email(@email) if @email
    @workspace_id = @params[:workspace_id]
    @requested_for = extract_email(@requested_for) if @requested_for
    @cc_emails = @cc_emails.map { |cc| extract_email(cc) } if @cc_emails
    @requested_for_id = @params[:requested_for_id]
  end

  private

  def validate_workspace_id
    errors.add(:workspace_id, :missing_field) and return if @workspace_id.blank?
    if Account.current.msp_client_acl?
      errors.add(:workspace_id, :user_not_in_workspace, workspace_id: @workspace_id) and return unless WorkspaceStrategies::Helpers::User.fetch('all_accessible_workspaces', User.current).include?(@workspace_id.to_i)
    end
    errors.add(:workspace_id, :invalid_workspace_id) unless Workspace.active_workspaces.exists?(display_id: @workspace_id)
  end

  def nested_child
    err_msg(:bundle_with_create_child_item, :item_id) if item.create_child?
  end

  def parent_ticket_type
    err_msg(:invalid_parent_ticket_type, :parent_ticket) if @parent_ticket.incident?
  end

  def minor_ticket
    err_msg(:parent_ticket_is_child, :parent_ticket) if @parent_ticket.minor_ticket?
  end

  def active_approvals
    err_msg(:parent_ticket_approval, :parent_ticket) if @parent_ticket.service_request? && @parent_ticket.approval_requested_or_approved? && !br_action_configured?(:ticket, ADD_CHILD_TICKET, @parent_ticket.workspace_id, !private_api?)
  end

  def err_msg(message, field)
    errors.add(field, code: :unprocessible_entity, message: message)
  end

  def current_account
    Account.current
  end

  def validate_params
    permitted_fields = private_api? ? Catalog::ApiItemConstants::PRIVATE_REQUESTED_ITEMS_FIELDS.dup : Catalog::ApiItemConstants::PUBLIC_REQUESTED_ITEMS_FIELDS.dup
    permitted_fields << :workspace_id if WorkspaceStrategies::Helpers::ServiceCatalog.fetch('workspace_id_from_param?')
    @params.permit(*(permitted_fields))
  end

  def child_item
    @params["child_items"].each_with_index do |child_item, index|
      errors.add("child_items_#{index}".to_sym, I18n.t("catalog.service_request.include_item_id")) and return unless child_item['service_item_id']
    end

    additional_item_ids = []
    mandatory_item_ids = []
    params_mandatory_item_ids = []
    fetch_additional_items.each do |item|
      additional_item_ids << item.display_id
      mandatory_item_ids << item.display_id if item["mandatory"] == 1
    end

    @params["child_items"].each_with_index do |child_item, index|
      service_item_id = child_item['service_item_id'].to_i
      if additional_item_ids.include? service_item_id
        params_mandatory_item_ids << service_item_id if mandatory_item_ids.include? service_item_id
      else
        errors.add("child_items_#{index}_service_item_id", I18n.t("catalog.service_request.not_an_additional_item"))
      end
    end

    @missing_mand_item_disp_ids = mandatory_item_ids - params_mandatory_item_ids
    errors.add(:child_items, I18n.t("catalog.service_request.mandatory_additional_item")) if @missing_mand_item_disp_ids.present?
  end

  def parent_field_type
    @item_custom_fields = @item.fetch_fields_api
    # validate_custom_fields attributes: display_id, params, custom_fields, is_child = false, default_fields = [], index = 0, support_portal = false, default_attachments = []
    validate_custom_fields(@item.display_id, @params["custom_fields"], @item_custom_fields, false, Catalog::ApiItemConstants::PUBLIC_REQUESTED_ITEMS_FIELDS.dup, 0, false, attachments)
  end

  def child_field_type
    item_arr = []
    @params["child_items"].each do |child_item|
      item_arr << child_item[:service_item_id]
    end
    @child_items = ((item_arr.size > 1) ? visible_items.sla_items : visible_items).where(display_id: item_arr)
    @params["child_items"].each_with_index do |child_item, index|
      service_item_id = child_item['service_item_id'].to_i
      db_child_item = @child_items.detect { |item| item.display_id == service_item_id }
      return unless db_child_item
      @child_custom_fields = {}
      child_custom_fields = db_child_item.fetch_fields_api
      @child_custom_fields[db_child_item.display_id] = child_custom_fields
      # validate_custom_fields attributes: display_id, params, custom_fields, is_child = false, default_fields = [], index = 0, support_portal = false, default_attachments = []
      validate_custom_fields(db_child_item.display_id, child_item["custom_fields"], @child_custom_fields[service_item_id], true, Catalog::ApiItemConstants::REQUESTED_CHILD_ITEMS_FIELDS.dup, index, false, child_item['attachments'])
    end
  end

  def visible_items
    item_scoper.visible.visible_to_user(User.current)
  end

  def fetch_additional_items
    return unless @item.package?
    applicable_to_workspace_id = construct_applicable_to_workspace_id(@params[:workspace_id], true)
    select_columns = 'catalog_items.id, catalog_items.display_id as display_id, catalog_additional_items.mandatory as mandatory'
    @item.additional_items.accessible_to_client(applicable_to_workspace_id).visible.active.visible_to_user(User.current).select(select_columns)
  end

  def store_error_for_br(error_key, error_value, field)
    item = field.try(:_parent_form)
    return unless item

    @item_field_name_error[item.id.to_s] ||= []
    @item_field_name_error[item.id.to_s].push({
      error_key: error_key,
      error_value: error_value,
      field_name: field.name
    })
  end

  def validate_requested_for
    return if @requested_for.blank? || @requested_for == @email || @item.requested_for.dig('api_config').present? || @item.requested_for.dig("conditions") && JSON.parse(@item.requested_for.dig("conditions")).length == 0
    user_id = Account.current.user_emails.find_by(email: @requested_for)&.user_id
    errors.add(:invalid_value, message: :invalid_user_email, email: @requested_for) unless validate_value(@item.requested_for, false, user_id, true)
  end

  def utf8_invalid_sequences
     utf8_seq_obj = Utils::Utf8::SequenceValidation.new(description: description, return_error_string: "invalid byte sequence in description")
     errors.add(:utf8_invalid_sequences, utf8_seq_obj.error) unless utf8_seq_obj.validate?
  end

  def from_and_to_date_value
    time_now = Time.zone.now
    req_from_date = Time.zone.parse(from_date)
    req_to_date = Time.zone.parse(to_date)
    return if (req_from_date > time_now) && (req_to_date > req_from_date)
    errors.add(:from_date, :invalid_from_date)
    errors.add(:to_date, :invalid_to_date)
  end

  def location_value
    location = Account.current.cmdb_locations.select(:id).find(location_id) rescue nil
    errors.add(:location_id, :invalid_location_id) unless location
  end

  def avail_asset_value
    asset = Account.current.config_items.active.loaner.select(:id).find(avail_asset) rescue nil
    errors.add(:avail_asset, :invalid_asset_id) unless asset
  end

  def custom_fields_validation
    if @params['custom_fields']
      attributes = build_attributes_for_field_validation(@item, @params['custom_fields'])
      error_fields = process_custom_validation(@item, attributes)
      add_custom_validation_errors(error_fields, @item) if error_fields.present?
    end

    child_items = @params['child_items']
    index = 0
    while index < child_items.size
      child_item = child_items[index]
      item = Catalog::Item.find_by(display_id: child_item[:service_item_id])
      attributes = build_attributes_for_field_validation(item, child_item['custom_fields'])
      error_fields = process_custom_validation(item, attributes)
      add_custom_validation_errors(error_fields, item, is_child_item: true, child_index: index) if error_fields.present?
      index += 1
    end
  end
end
