# frozen_string_literal: true
class Contract::ContractValidation
  def self.create(params, action, item, account, allow_string_param = false, channel_api = false)
    "Contract::ContractValidation::#{action.to_s.classify}".constantize.new(params, action, item, account, allow_string_param, channel_api)
  end

  class BaseValidation < ApiValidation
    attr_accessor :name, :description_html, :contract_id, :vendor_id,
                  :contract_type, :group_id, :auto_renew,
                  :notify_expiry, :notify_before, :to_emails,
                  :start_date, :end_date, :approver_id, :attachments,
                  :custom_fields, :application_id, :license_type,
                  :license_key, :cost, :associated_asset_ids, :item, :billing_cycle,
                  :item_cost_details, :current_account, :current_action, :cust_fields, :input_custom_fields, :cntr_type, :software_type, :request_params, :warranty_type, :workspace_id, :channel_api

    validates :name, :contract_id, data_type: { rules: String, allow_nil: false },
              custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING, minimum: 1, message: :too_long_too_short }
    validates :description_html, :license_key,
              data_type: { rules: String, allow_nil: true },
              custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING, message: :too_long }
    validates :license_type,
              data_type: { rules: String },
              custom_inclusion: { in: Contract::ContractConstants::LICENSE_TYPE_VALUES.values.map { |i| i.parameterize('_') }}, allow_nil: false
    validates :vendor_id, :contract_type, custom_numericality: { ignore_string: :allow_string_param }
    validates :cost,
              custom_numericality: { only_integer: false, greater_than: 0, less_than: ( max_deci_val = Cmdb::CmdbConstants::MAX_COST_VAL ),
              custom_message: :max_number_exceeded, message_options: { max_value: max_deci_val - 0.01 }, ignore_string: :allow_string_param }, allow_nil: true
    validates :auto_renew, :notify_expiry, data_type: { rules: 'Boolean', ignore_string: :allow_string_param }
    validates :group_id, :vendor_id, :approver_id, :application_id, :contract_type,
              custom_numericality: { allow_nil: true, only_integer: true, greater_than: 0, ignore_string: :allow_string_param }
    validates :application_id, custom_numericality: { ignore_string: :allow_string_param }, if: -> { software_type }
    validates :notify_before,
              custom_numericality: { only_integer: true, greater_than: 0, less_than_or_equal_to: (max_notify_days = Contract::ContractConstants::MAX_NOTIFY_BEFORE),
              custom_message: :max_number_exceeded, message_options: { max_value: max_notify_days }, ignore_string: :allow_string_param, allow_nil: true }
    validates :to_emails,
              custom_length: { maximum: 50, message: :max_notify_to},
              data_type: { rules: Array, allow_nil: true},
              array: { data_type: { rules: String }, custom_format: { with: ApiConstants::EMAIL_VALIDATOR, accepted: :'valid email address', allow_nil: true }}
    validates :start_date, :end_date, date_time: true, allow_nil: true
    validates :associated_asset_ids,
              custom_length: { maximum: 5000, message: :max_contract_items},
              data_type: { rules: Array, allow_nil: true},
              array:{ custom_numericality:{ only_integer: true, greater_than: 0 }}
    validates :custom_fields, data_type: { rules: Hash }
    validates :custom_fields, custom_field: {  custom_fields: {
                                validatable_custom_fields: proc { |x|
                                x.custom_non_dropdown_fields },
                                required_attribute: proc { |x| x.get_required_attribute },
                                ignore_string: :allow_string_param
                                }
                              }
    validates :attachments,
              data_type: { rules: Array, allow_nil: true }, array: { data_type: { rules: ApiConstants::UPLOADED_FILE_TYPE, allow_nil: true } }
    validates :attachments,
              file_size:  {
                  max: proc { AccountConstants.max_attachment_size_bytes },
                  base_size: proc { |x| ValidationHelper.attachment_size(x.item) }
              }
    validates :billing_cycle,
              data_type: { rules: String }, custom_inclusion: { in: Contract::ContractConstants::BILLING_CYCLE_ID_TO_VALUE.values.map { |a| a.to_s }}, allow_nil: false
    validates :item_cost_details,
              custom_length: { maximum: Contract::ContractConstants::MAXIMUM_ALLOWED_RENEWAL_ITEMS, message: :max_contract_line_items},
              data_type: { rules: Array, allow_nil: true},
              array: { data_type: { rules: Hash, allow_nil: false }}

    validates :workspace_id, custom_numericality: {allow_nil: false, only_integer: true, greater_than: 0, ignore_string: :allow_string_param}

    CHECK_PARAMS_SET_FIELDS = ( %w( custom_fields ) ).freeze

    def initialize(account, action, request_params, item, allow_string_param, channel_api)
      super(request_params, item, allow_string_param)
      self.request_params = request_params
      self.current_account = account
      self.current_action = action.to_s
      self.input_custom_fields = request_params[:custom_fields]
      self.channel_api = channel_api
    end

    def custom_non_dropdown_fields
      cust_fields.select { |cf| cf.field_type != :custom_dropdown }
    end

    def attributes_to_be_stripped
      Contract::ContractConstants::ATTRIBUTES_TO_BE_STRIPPED
    end

    def get_required_attribute
      return if channel_api
      :required
    end
  end

  class Create < BaseValidation
    validates :name, :contract_id, required: true
    validates :vendor_id, :contract_type, required: true
    validates :cost, required: true, if: -> { !(software_type || warranty_type) }
    validates :notify_before, :to_emails, :end_date, required: true, if: -> { notify_expiry.eql? true }
    validates :start_date, :end_date, required: true, if: -> { (auto_renew.eql? true) || (cntr_type && !software_type) }
    validates :application_id, required: true, if: -> { software_type }
    validates :approver_id, required: true, if: Proc.new { cntr_type&.approval_required }

    def initialize(request_params, action, item, account, allow_string_param = false, channel_api = false)
      super(account, action, request_params, item, allow_string_param, channel_api)
      self.cntr_type = current_account.cmdb_contract_types.find_by(contract_type_id: request_params['contract_type'])
      self.software_type = (cntr_type && (cntr_type.contract_type_id == Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software]))
      self.warranty_type = (cntr_type && (cntr_type.contract_type_id == Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:warranty]))
      self.cust_fields = cntr_type&.custom_fields || []
      fill_custom_fields(request_params, request_params['custom_fields']) if input_custom_fields
    end
  end

  class Update < BaseValidation
    validates :notify_before, required: true, if: -> { (notify_expiry.eql? true) && !item.send('notify_before') }
    validates :to_emails, required: true, if: -> { ((notify_expiry.eql? true) && to_emails.blank? && !item.send('to_emails')) || (item.notify_expiry && (request_params.key? :to_emails) && to_emails.blank?) }
    validates :start_date, required: true, if: -> { (auto_renew.eql? true) && !item.send('start_date') }
    validates :end_date, required: true, if: -> { ((notify_expiry.eql? true) || (auto_renew.eql? true)) && !item.send('end_date') }
    validate :validate_ws_id, if: -> { @action.eql?(:update) && workspace_id.present? }

    def initialize(request_params, action, item, account, allow_string_param = false, channel_api = false)
      super(account, action, request_params, nil, allow_string_param, channel_api)
      self.item = item
      @action = action
      self.cntr_type = item.type
      self.software_type = item.software_contract?
      self.cust_fields = cntr_type&.custom_fields || []
      fill_custom_fields(request_params, item.custom_field) if item.try(:custom_field).present?
    end

    def validate_ws_id
      errors.add(:workspace_id, I18n.t('validation.invalid_ws_params', module: 'Contract')) unless item.workspace_id == workspace_id
    end
  end

  class MoveWorkspace < BaseValidation
    validates :workspace_id, data_type: { rules: Integer, allow_nil: false }

    def initialize(request_params, action, item, account, allow_string_param = false, channel_api = false)
      super(account, action, request_params, nil, allow_string_param, channel_api)
      self.item = item
      @action = action
      self.cntr_type = item.type
      self.software_type = item.software_contract?
      self.cust_fields = cntr_type&.custom_fields || []
      fill_custom_fields(request_params, item.custom_field) if item.try(:custom_field).present?
    end
  end

  class Search < ApiValidation
    attr_accessor :q, :qf
    validates :q, required: true, allow_nil: false, data_type: { rules: String }
    validates :qf, required: true, allow_nil: false, data_type: { rules: String }
  end

  class Reject < ApiValidation
    attr_accessor :reason_to_reject

    validates :reason_to_reject, required: true, allow_nil: false, data_type: { rules: String },
              custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING, minimum: 1, message: :too_long_too_short }
  end
end
