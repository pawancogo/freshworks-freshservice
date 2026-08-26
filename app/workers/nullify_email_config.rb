# frozen_string_literal: true

class NullifyEmailConfig < BaseWorker
  sidekiq_options queue: :scripts, retry: 1

  def perform(args)
    return if args[:email_config_id].nil?
    @email_config_id = args[:email_config_id]
    nullify_email_config_in_tickets
    nullify_email_config_in_itil
  end

  private

  def nullify_email_config_in_tickets
    Account.current.tickets.where(email_config_id: @email_config_id).select(:id).find_in_batches(batch_size: 300) do |tickets|
      Helpdesk::Ticket.where(id: tickets.map(&:id), email_config_id: @email_config_id).update_all(email_config_id: nil)
    end
  end

  def nullify_email_config_in_itil
    Account.current.send(:problems).where(email_config_id: @email_config_id).select(:id).find_in_batches(batch_size: 300) do |problems|
      Itil::Problem.where(id: problems.map(&:id), email_config_id: @email_config_id).update_all(email_config_id: nil)
    end
    Account.current.send(:itil_changes).where(email_config_id: @email_config_id).select(:id).find_in_batches(batch_size: 300) do |changes|
      Itil::Change.where(id: changes.map(&:id), email_config_id: @email_config_id).update_all(email_config_id: nil)
    end
    Account.current.send(:releases).where(email_config_id: @email_config_id).select(:id).find_in_batches(batch_size: 300) do |releases|
      Itil::Release.where(id: releases.map(&:id), email_config_id: @email_config_id).update_all(email_config_id: nil)
    end
  end
end
