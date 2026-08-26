# frozen_string_literal: true

module Workflow
  module ApprovalSetsHelper
    include Itil::ApprovalHelperMethods

    def workflow_approval_sets_status(approval_chain_status, approval_type, approval_sets)
      approval_sets_statuses = approval_sets.map { |approval_set| approval_set[:transformed_approval_status] }
      return ::Approval::Record::Base::APPROVAL_STATUS_ID_BY_KEY[:cancelled] if approval_sets_cancelled?(approval_sets_statuses)
      # exclude cancelled approval sets
      approval_sets_statuses = exclude_cancelled_status(approval_sets_statuses)
      compute_approval_set_status(approval_chain_status, approval_type, approval_sets_statuses, approval_sets)
    end

    def exclude_cancelled_status(approval_sets_statuses)
      approval_sets_statuses.select { |approval_set_status| approval_set_status != ::Approval::Record::Base::APPROVAL_STATUS_ID_BY_KEY[:cancelled] }
    end

    def first_responded_approval_set_status(approval_sets)
      approved_rejected_approval_sets = approval_sets.select { |as| as[:transformed_approval_status].in?(Itil::Approval::APPROVED_OR_REJECTED) }
      first_responded_approval_set = approved_rejected_approval_sets.min_by { |as| as[:updated_at] }
      first_responded_approval_set.present? ? first_responded_approval_set[:transformed_approval_status] : ::Approval::Record::Base::APPROVAL_STATUS_ID_BY_KEY[:requested]
    end

    def approval_sets_cancelled?(approval_sets_statuses)
      approval_sets_statuses.uniq.size == 1 && approval_sets_statuses.uniq[0] == ::Approval::Record::Base::APPROVAL_STATUS_ID_BY_KEY[:cancelled]
    end

    def compute_approval_set_status(approval_chain_status, approval_type, approval_sets_statuses, approval_sets)
      case ::Workflow::Constants::WORKFLOW_RESUMPTION_TYPES_BY_KEY[approval_type]
      when :approval_status
        status = approval_chain_status
      when :anyone
        status = approval_by_anyone(approval_sets_statuses)
      when :majority
        status = approval_by_majority(approval_sets_statuses)
      when :first_responder
        status = first_responded_approval_set_status(approval_sets)
      else
        status = approval_by_everyone(approval_sets_statuses)
      end
      status
    end

    def clear_wf_event_from_approval_sets(params)
      result = ::ApprovalGroup::Service.call(params: params, parent_obj: nil, options: { client_type: :private }, action: :bulk_update_approvals_set)
      return if result.success?
      Rails.logger.error("Error while clearing wf_event_id references from approval set for account_id: #{Account.current.id}. Error: #{result.response.inspect}")
      handler = ::Workflow::Exceptions::ExceptionHandler.new(:Approval)
      handler.handle_grpc_failure(result)
    end
  end
end
