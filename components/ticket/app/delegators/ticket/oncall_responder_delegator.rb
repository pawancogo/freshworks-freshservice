# frozen_string_literal: true

module Ticket
  class OncallResponderDelegator < BaseDelegator
    validate :validate_ticket_state, :validate_group_id, :validate_ticket_assigned_group, :validate_duplicate_entry, :validate_user_ids

    def initialize(params, ticket)
      @current_account = Account.current
      @group_ids = params[:group_ids] || []
      @user_ids = params[:user_ids] || []
      @ticket = ticket
    end

    private

    def responders
      @responders ||= @ticket.ticket_responders
    end

    def validate_ticket_assigned_group
      return if errors.present? || @group_ids.blank?
      group_id = @ticket.group_id
      return unless group_id && @group_ids.include?(group_id)
      errors.add(:group_ids, message: 'responder assigned already', code: :unprocessible_entity)
    end

    def validate_group_id
      return if errors.present? || @group_ids.blank?
      existing_group_count = @current_account.groups_from_cache.select do |group|
        @group_ids.include?(group.id) && group.schedule?
      end.length
      if existing_group_count != @group_ids.count
        errors.add(:group_ids, message: 'invalid group_id', code: :unprocessible_entity)
      else
        responder_groups_count = responders.where(object_type: :group).count
        return unless responder_groups_count + @group_ids.count > ApiTicketConstants::MAX_RESPONDER_GROUPS_LENGTH
        errors.add(:limit, message: 'responder limit exceeded', code: :unprocessible_entity)
      end
    end

    def validate_user_ids
      return if errors.present? || @user_ids.blank?
      existing_user_count = @current_account.users.where(id: @user_ids, helpdesk_agent: true).count
      if existing_user_count != @user_ids.count
        errors.add(:user_ids, message: 'invalid user_id', code: :unprocessible_entity)
      else
        responder_agents_count = responders.where(object_type: :user).count
        return unless responder_agents_count + @user_ids.count > ApiTicketConstants::MAX_RESPONDER_AGENTS_LENGTH
        errors.add(:limit, message: 'responder limit exceeded', code: :unprocessible_entity)
      end
    end

    def validate_duplicate_entry
      return if errors.present?
      responders.each do |item|
        if item.object_type == 'group' && @group_ids.present? && @group_ids.include?(item.object_id)
          errors.add(:group_ids, message: 'responder already linked', code: :unprocessible_entity)
          break
        end
        if item.object_type == 'user' && @user_ids.present? && @user_ids.include?(item.object_id)
          errors.add(:user_ids, message: 'responder already linked', code: :unprocessible_entity)
          break
        end
      end
    end

    def validate_ticket_state
      return unless invalid_ticket_state?
      errors.add(:ticket_id, message: 'invalid ticket state', code: :unprocessible_entity)
    end

    def invalid_ticket_state?
      @ticket.closed? || @ticket.resolved? || @ticket.deleted? || @ticket.spam? || !@ticket.oncall_ticket_type?
    end
  end
end
