# frozen_string_literal: true
module WorkflowService
  class WorkflowValidation < ApiValidation
    ATTRS = %i(item name description workflow_type module_id position status workspace_id updated_at created_at token deleted)
    attr_accessor(*ATTRS)

    validates :name, data_type: { rules: String }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING, message: :too_long_too_short }
    validates :description, data_type: { rules: String, allow_nil: true }
    validates :workflow_type, numericality: { minimum: 0, maximum: 1 }, allow_nil: true
    validates :module_id, data_type: { rules: Integer }, inclusion: { in: Workflow::WF_MODULES_LIST_INVERTED.keys }, allow_nil: true
    validates :position, data_type: { rules: Integer }, allow_nil: true
    validates :status, data_type: { rules: Integer }, inclusion: { in: Workflow::STATES.values }, allow_nil: true
    validates :workspace_id, required: true, data_type: { rules: Integer }
    validates :created_at, :updated_at, date_time: { allow_nil: true }
    validates :token, required: true, data_type: { rules: String }
    validates :deleted, data_type: { rules: 'Boolean' }
    validate :out_of_sync

    def initialize(request_params, item = nil)
      @item = item
      super(request_params.to_h, item)
    end

    def out_of_sync
      errors.add(:workflow, I18n.t('admin.workflow.out_of_sync')) if item.updated_at.to_i != token.to_i
    end
  end
end
