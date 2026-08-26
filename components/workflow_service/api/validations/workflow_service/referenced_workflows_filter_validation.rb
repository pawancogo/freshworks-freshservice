# frozen_string_literal: true
module WorkflowService
  class ReferencedWorkflowsFilterValidation < FilterValidation
    attr_accessor :sort_by, :workflow_type, :filter_hash

    validates :sort_by, custom_inclusion: { in: %w[last_updated workspace_id name status], ignore_string: :allow_string_param }
    validates :workflow_type, required: true, data_type: { rules: String, allow_nil: false }, custom_inclusion: { in: %w[subflow], ignore_string: :allow_string_param }

    def initialize(request_params, item = nil, allow_string_param = true)
      request_params[:sort_by] = 'last_updated' if request_params[:sort_by].blank?
      request_params[:order_type] = 'desc' if request_params[:order_type].blank?
      @filter_hash = request_params.to_h
      super(request_params, item, allow_string_param)
    end
  end
end
