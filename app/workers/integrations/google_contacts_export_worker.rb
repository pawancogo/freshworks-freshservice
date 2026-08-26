# frozen_string_literal: true

class Integrations::GoogleContactsExportWorker < BaseWorker
  include Integrations::GoogleContactsUtil
  include Helpdesk::ToggleEmailNotification

  sidekiq_options queue: :integrationbg_Worker

  def perform(args)
    google_account = Integrations::GoogleAccount.where('id = ? AND account_id = ?', args[:google_account_id], Account.current.id).first
    add_google_contact(args, google_account) if google_account.present?
  rescue StandardError => e
    Rails.logger.info "Exception occurred while batch creating contacts:: #{e.inspect} :: Google account :: #{google_account.inspect}"
    google_account.last_sync_status = { status: :error }
    google_account.save!
    send_error_email(google_account.last_sync_status, args[:options])
  end

  private

  def add_google_contact(args, google_account)
    contacts_slice = args[:contacts].each_slice(200).to_a
    contacts_slice_clone = contacts_slice.clone
    stats = [[0, 0, 0], [0, 0, 0]]
    contacts_slice.each do |contact_list|
      begin
        stats = update_stats(google_account, contact_list, stats)
        contacts_slice_clone.shift
      rescue RestClient::TooManyRequests
        Rails.logger.info "Re-enqueuing the job for google account :: #{google_account.inspect}"
        re_enqueue_job({ google_account_id: args[:google_account_id], contacts: contacts_slice_clone.flatten, options: args[:options] })
        break
      end
    end
    save_and_notify(google_account, stats, args[:options]) if contacts_slice_clone.length.zero?
  end

  # stats will be updated based on google contact addition
  def update_stats(google_account, contact_list, stats)
    google_contacts_user_objects = google_account.convert_to_user_objects(contact_list)
    google_stats = google_account.safe_send(:add_google_contact, google_contacts_user_objects, true)
    stats[0][0] += google_stats[0]
    stats[1][0] += google_stats[1]
    stats
  end

  def re_enqueue_job(params)
    SidekiqWorker.enqueue_at(1.minute.from_now, Integrations::GoogleContactsExportWorker, params)
  end

  def save_and_notify(google_account, stats, options)
    Rails.logger.info "last_sync_status for google account: #{google_account.inspect} :: #{stats.inspect}"
    google_account.last_sync_status[:status] = :success
    google_account.last_sync_status[:google_stats] = stats
    google_account.last_sync_time = Time.zone.now
    google_account.save!
    enable_notification(google_account.account)
    send_success_email(google_account.last_sync_status, options)
  end
end
