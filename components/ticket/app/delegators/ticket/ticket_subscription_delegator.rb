# frozen_string_literal: true

class Ticket::TicketSubscriptionDelegator < BaseDelegator
  attr_accessor :ticket

  validate :validate_id, if: -> { self[:id] }
  validate :validate_user_id, if: -> { ticket && self[:user_id] }

  def initialize(params)
    @current_account = Account.current
    super(params)
  end

  def validate_id
    ticket = @current_account.tickets.permissible(User.current).visible.find_by(display_id: self[:id])
    unless ticket
      errors.add(:ticket_id, :ticket_not_found)
      return
    end
    self.ticket = ticket
  end

  def validate_user_id
    user = @current_account.all_users.exists?(id: self[:user_id])
    errors.add(:user_id, :user_not_found) unless user
  end
end
