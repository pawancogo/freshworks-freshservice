# frozen_string_literal: true

module ContactBulkActionConcern
  extend ActiveSupport::Concern

  private

  def unblock_users(user_ids)
    users_hash = { action: 'unblock', success: [], failure: [] }
    Array(user_ids).each do |user_id|
      user = current_account.all_contacts.find_by(id: user_id)
      Rails.logger.info("Account id: #{current_account.id} :: Contact id: #{user_id} is unlocked") if process_unblock(user, user_id, users_hash)
    rescue => e
      users_hash[:failure] << user_id
      Rails.logger.error("Account id: #{current_account.id} :: Error while unlocking contact id: #{user_id} :: #{e.message}")
    end
    SidekiqWorker.enqueue(Ticket::RestoreAllSpamTickets, user_ids: users_hash[:success], account_id: current_account.id) if users_hash[:success].present?
    users_hash
  end

  def process_unblock(user, user_id, users_hash)
    if user.blank? || !can_unblock_user?(user)
      users_hash[:failure] << user_id
      return false
    end

    unlock_user(user)
    users_hash[:success] << user_id
    true
  end

  def can_unblock_user?(user)
    return false unless user.blocked_at.present? || user.deleted?
    return true if user.blocked_at.present? && user.blocked_at <= (Time.zone.now + 5.days).to_fs(:db)
    return true if user.deleted? && user.deleted_at.present? && user.deleted_at <= (Time.zone.now + 5.days).to_fs(:db)
    false
  end

  def unlock_user(user)
    if user.blocked_at.present?
      user.update_column_with_audit_logs(whitelisted: true, blocked: false, blocked_at: nil)
    else
      user.update_columns(whitelisted: true, deleted: false, blocked_at: nil)
    end
  end

  def restore_users(user_ids, portal = nil)
    users_hash = { action: 'activation', success: [], failure: [], alias_taken_failure: [] }
    users = current_account.all_contacts.includes(account: :itil_subscription).where(id: Array(user_ids))
    account = Account.includes(:itil_subscription , :subscription).find(current_account.id)
    requester_limit = account.requester_limit.to_i
    itil_free = account.itil_free_plan?
    users.each do |user|
      if Account.current.login_with_alias?
        alias_taken_emails = validate_user_aliases(user)
        unless alias_taken_emails.empty?
          users_hash[:alias_taken_failure].concat(alias_taken_emails)
          next
        end
      end
      (!user.requester_limit_reached?(itil_free, requester_limit) && user.reactivate_contact!(portal)) ? (users_hash[:success] << user.id) : (users_hash[:failure] << user.id)
    end
    users_hash
  end
end
