# frozen_string_literal: true

module Itil
  module PirApprovalMechanism
    extend ActiveSupport::Concern

    included do
      before_update :handle_approval_status_transition, if: -> { will_save_change_to_state? }
      before_update :handle_approval_content_changes, if: -> { !will_save_change_to_state? }
      before_destroy :cancel_approval_chain
    end

    def set_approval_status(status = Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:not_requested], approval)
      return if should_skip_approval_status_update?(status)

      ActiveRecord::Base.transaction do
        self.status_approval = approval
        handle_state_transition_for_requested_approval(status)
        update_approval_status_with_error_handling(status)
      end
    end

    # Cancel all pending approval chains for this PIR
    def cancel_approval_chain
      begin
        ::ApprovalChain::Service.call(parent_obj: self, options: { client_type: :private, view: :private_index}, action: :cancel_approval_groups)
      rescue => e
        Rails.logger.error "Failed to cancel approval chains for PIR #{id}: #{e.message}"
        Rails.logger.error "Backtrace: #{e.backtrace.join("\n")}" if e.backtrace
        # Continue execution even if approval chain cancellation fails
      end
    end

    def approval_status_hash
      {
        id: approval_status_before_type_cast,
        name: approval_status.humanize
      }
    end

    # Helper methods for approval status checks
    # Override the methods from Itil::ApprovalActions to work correctly with Rails enum
    %w[requested approved rejected cancelled].each do |status|
      define_method "approval_#{status}?" do
        approval_status == status
      end
    end

    private

    # Check if approval status update should be skipped
    def should_skip_approval_status_update?(status)
      cancelled_status = Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled]
      approved_status = Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved]
      rejected_status = Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected]

      if approval_cancelled? && [approved_status, rejected_status, cancelled_status].include?(status)
        Rails.logger.info "PIR #{id}: Skipping approval_status override via sync_status channel api when cancelled on monolith side - current status is cancelled and incoming status is #{Itil::Approval::APPROVAL_TOKEN_BY_KEY[status]}"
        return true
      end

      false
    end

    # Handle state transition when approval status is being set to requested
    def handle_state_transition_for_requested_approval(status)
      self.state = :draft if published? && status == Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]
    end

    # Update approval status with proper error handling
    def update_approval_status_with_error_handling(status)
      update(approval_status: status)
    rescue => e
      Rails.logger.error "Failed to update approval_status for PIR #{id}: #{e.message}"
      Rails.logger.error "Backtrace: #{e.backtrace.join("\n")}" if e.backtrace
      raise # Re-raise to maintain transaction rollback behavior
    end

    # Handle approval status transitions when PIR state changes
    def handle_approval_status_transition
      # Draft to Published transition logic (before_update uses :will_save tracking)
      if state_changed_from_draft_to_published?(tracking: :will_save) && approval_requested?
        self.approval_status = :cancelled
        cancel_approval_chain
      # Published to Draft transition logic (before_update uses :will_save tracking)
      elsif state_changed_from_published_to_draft?(tracking: :will_save) && (approval_approved? || approval_rejected?)
        # The chain cannot be cancelled once it is in approved/rejected state. So just cancel the approval status on itildesk side.
        self.approval_status = :cancelled
      end
    end

    # Handle approval status changes when PIR content is edited
    def handle_approval_content_changes
      return unless content_attributes_changed?
      if approval_requested?
        # For requested approvals, cancel the approval and the approval chains
        # The chain might not get cancelled when we call the cancel_approval_chain method.
        # The reason is that if there are partial approvals (some approved, some pending), the cancel action only cancels the pending ones
        # causing the final chain status to be determined by the existing approvals which could be approved or rejected based on the chain config.
        self.approval_status = :cancelled
        cancel_approval_chain
      elsif approval_approved? || approval_rejected?
        # For approved/rejected approvals, just cancel the approval status
        self.approval_status = :cancelled
      end
    end

    # Use tracking: :will_save for before_update, tracking: :saved for after_commit
    def state_changed_from_draft_to_published?(tracking: :will_save)
      state_change = fetch_state_change(tracking)
      return false unless state_change

      old_state, new_state = state_change
      old_was_draft = (self.class.states[old_state] == self.class.states[:draft])
      new_is_published = (self.class.states[new_state] == self.class.states[:published])

      old_was_draft && new_is_published
    end

    # Use tracking: :will_save for before_update, tracking: :saved for after_commit
    def state_changed_from_published_to_draft?(tracking: :will_save)
      state_change = fetch_state_change(tracking)
      return false unless state_change

      old_state, new_state = state_change
      old_was_published = (self.class.states[old_state] == self.class.states[:published])
      new_is_draft = (self.class.states[new_state] == self.class.states[:draft])

      old_was_published && new_is_draft
    end

    # Fetch state change based on tracking type
    def fetch_state_change(tracking)
      case tracking
      when :will_save
        return nil unless will_save_change_to_state?
        changes_to_save['state']
      when :saved
        return nil unless saved_change_to_state?
        saved_change_to_state
      end
    end
  end
end
