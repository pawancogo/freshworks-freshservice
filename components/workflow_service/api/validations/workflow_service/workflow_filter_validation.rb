# frozen_string_literal: true
module WorkflowService
  class WorkflowFilterValidation < ApiValidation
    ATTRS = %i(workflow_type module_id status updated_at created_at last_updated_user_id deleted filter_hash activated_by deactivated_by activated_at deactivated_at)
    DATETIME_ATTRS = %i(months_ago time_range)
    attr_accessor(*ATTRS)

    validates :workflow_type, numericality: { minimum: 0, maximum: 1 }, allow_nil: true
    validates :module_id, data_type: { rules: Integer }, inclusion: { in: Workflow::WF_MODULES_LIST_INVERTED.keys }, allow_nil: true
    validates :status, data_type: { rules: String, allow_nil: true }
    validates :updated_at, data_type: { rules: Hash, allow_nil: true },
      hash: {
        months_ago: { data_type: { rules: Integer, allow_nil: true } },
        time_range: { data_type: { rules: String, allow_nil: true } }
      }
    validates :created_at, data_type: { rules: Hash, allow_nil: true },
      hash: {
        months_ago: { data_type: { rules: Integer, allow_nil: true } },
        time_range: { data_type: { rules: String, allow_nil: true } }
      }
    validates :activated_at, data_type: { rules: Hash, allow_nil: true },
      hash: {
        months_ago: { data_type: { rules: Integer, allow_nil: true } },
        time_range: { data_type: { rules: String, allow_nil: true } }
      }
    validates :deactivated_at, data_type: { rules: Hash, allow_nil: true },
      hash: {
        months_ago: { data_type: { rules: Integer, allow_nil: true } },
        time_range: { data_type: { rules: String, allow_nil: true } }
      }
    validates :last_updated_user_id, data_type: {rules: String, allow_nil: true }
    validates :activated_by, data_type: {rules: String, allow_nil: true }
    validates :deactivated_by, data_type: {rules: String, allow_nil: true }
    validates :deleted, data_type: { rules: 'Boolean', allow_nil: true }
    validate :validate_hash

    def initialize(request_params, item = nil)
      self.skip_hash_params_for_parameters = %w(created_at, updated_at)
      @filter_hash = request_params.to_h
      super(request_params.to_h, item)
    end

    def validate_hash
      un_permitted_keys = []
      un_permitted_keys << filter_hash.keys.reject { |filter_name| ATTRS.include?(filter_name.to_sym) }
      validate_timestamp_hash('created_at', un_permitted_keys)
      validate_timestamp_hash('updated_at', un_permitted_keys)
      un_permitted_keys.flatten!
      errors.add(:un_permitted_params_found, un_permitted_keys.join(',')) if un_permitted_keys.present?
    end

    def validate_timestamp_hash(key, un_permitted_keys)
      return if filter_hash[key].blank?
      un_permitted_keys << filter_hash[key].keys.reject { |filter_name| DATETIME_ATTRS.include?(filter_name.to_sym) }
    end
  end
end
