# frozen_string_literal: true

# We are inheriting this from OncallResponderDelegator as it returns the first error which has occurred which makes sense at
# a controller level as the user can modify the params. But for workflows we need to exclude the erroneous groups and process the rest.
# For that we will need accumulated list of errors with the invaid ids as well.

module Ticket
  class OncallWorkflowResponderDelegator < OncallResponderDelegator
    # Please don't change the sequence as we are doing early return for invalid_ticket_state and limit exhaustion while accumulating the errors for other cases.
    validate :validate_ticket_state, :validate_responders_limit, :validate_group_id, :validate_ticket_assigned_group, :validate_duplicate_entry

    def initialize(params, ticket)
      @group_ids = params[:group_ids]
      @ticket = ticket
    end

    private

    def validate_ticket_state
      invalid_state, reason = invalid_ticket_state_and_reason
      return if exigent_errors_present? || !invalid_state
      errors.add(:ticket_id, message: I18n.t("ticket.oncall.responder_validation_errors.invalid_ticket_state.#{reason}"), code: :invalid_ticket_state, group_ids: @group_ids)
    end

    def validate_responders_limit
      return if exigent_errors_present?
      responder_groups_count = responders.length
      return unless responder_groups_count + @group_ids.count > Ticket::ApiTicketConstants::MAX_RESPONDER_GROUPS_LENGTH
      errors.add(:responder_limit, message: I18n.t('ticket.oncall.responder_validation_errors.responder_limit_exceeded', max_limit: Ticket::ApiTicketConstants::MAX_RESPONDER_GROUPS_LENGTH), code: :responder_limit_exceeded, group_ids: @group_ids)
    end

    def validate_group_id
      return if exigent_errors_present?

      deleted_group_ids = []
      scheduleless_group_ids = []
      group_cache = @ticket.workspace.groups_from_cache.index_by(&:id)

      @group_ids.each do |group_id|
        group = group_cache[group_id]
        deleted_group_ids << group_id and next if group.nil?
        scheduleless_group_ids << group_id unless group.schedule?
      end

      # deleted groups activity will create confusion as the options in workflow menu will not raise anything.
      # errors[:group_ids] << {message: I18n.t('ticket.oncall.responder_validation_errors.deleted_groups'), code: :deleted_groups, group_ids: deleted_group_ids} if deleted_group_ids.present?
      errors.add(:group_ids, message: I18n.t('ticket.oncall.responder_validation_errors.scheduleless_groups'), code: :scheduleless_groups, group_ids: scheduleless_group_ids) if scheduleless_group_ids.present?
    end

    def validate_ticket_assigned_group
      return if exigent_errors_present?
      group_id = @ticket.group_id
      return unless group_id && @group_ids.include?(group_id)
      errors.add(:group_ids, message: I18n.t('ticket.oncall.responder_validation_errors.assigned_group'), code: :assigned_group, group_ids: [group_id])
    end

    def validate_duplicate_entry
      return if exigent_errors_present? || responders.empty?
      duplicate_group_ids = responders.select { |responder| @group_ids.include?(responder.object_id) }.map(&:object_id)

      return unless duplicate_group_ids.any?
      errors.add(:group_ids, message: I18n.t('ticket.oncall.responder_validation_errors.responder_already_assigned'), code: :responder_already_assigned, group_ids: duplicate_group_ids)
    end

    # wrt to the workflow there will be no scope of adding responders if the ticket is not valid or if the responders limit has reached.
    def exigent_errors_present?
      errors.present? && (errors.include?(:ticket_id) || errors.include?(:responder_limit))
    end

    def invalid_ticket_state_and_reason
      reason = case
        when @ticket.closed? then :closed
        when @ticket.resolved? then :resolved
        when @ticket.deleted? then :deleted
        when @ticket.spam? then :spam
        when !@ticket.oncall_ticket_type? then :invalid_ticket_type
      end

      [reason.present?, reason]
    end
  end
end
