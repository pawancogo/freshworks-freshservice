# frozen_string_literal: true

module Ticket
  class PirSharingService
    include Ticket::Concerns::PirSharersCentralPublisher

    attr_reader :pir, :params, :errors, :status

    def initialize(pir:, params:)
      @pir = pir
      @params = params
      @errors = {}
      @status = nil
      @added_users_info = []
    end

    def call
      # Atomic operation - all or nothing
      ActiveRecord::Base.transaction do
        create_sharers
      end

      # Publish to central AFTER transaction commits successfully
      if @added_users_info.any?
        publish_sharer_activity(
          model_changes: { pir_sharers: { added: @added_users_info } },
          action: 'share',
          count: @added_users_info.size
        )
      end

      self
    rescue ActiveRecord::RecordInvalid => e
      @errors[:base] = [e.message]
      @status = :unprocessable_entity
      self
    rescue => e
      @errors[:base] = ['Failed to create sharers']
      @status = :internal_server_error
      Rails.logger.error("PIR Sharing Service Error: #{e.message}\n#{e.backtrace.join("\n")}")
      self
    end

    def success?
      @errors.empty?
    end

    private

    def create_sharers
      @shared_by = User.current
      new_sharer_ids = filter_new_sharer_ids
      return if new_sharer_ids.empty?

      insert_sharers(new_sharer_ids)
      cache_user_info(new_sharer_ids)
      log_successful_grant(new_sharer_ids)

      # Send email notifications to newly shared users
      send_share_emails(new_sharer_ids, @shared_by) if new_sharer_ids.any?
    end

    def filter_new_sharer_ids
      existing_sharer_ids = @pir.sharers.pluck(:user_id)
      (params[:sharer_ids] - existing_sharer_ids).uniq
    end

    def insert_sharers(new_sharer_ids)
      # Note: insert_all skips ActiveRecord callbacks, so we must manually set timestamps and account_id
      timestamp = Time.current
      records = new_sharer_ids.map do |user_id|
        {
          user_id: user_id,
          module_id: @pir.id,
          module_type: Itil::Sharer::MODULE_TYPES[:post_incident_report],
          account_id: Account.current.id,
          created_at: timestamp,
          updated_at: timestamp
        }
      end

      Itil::Sharer.insert_all(records) if records.any?
    end

    def cache_user_info(new_sharer_ids)
      @added_users_info = Account.current.users
        .where(id: new_sharer_ids)
        .map { |user| { id: user.id, name: user.name } }
    end

    def log_successful_grant(new_sharer_ids)
      Rails.logger.info(
        "PIR Sharers Granted | PIR ID: #{@pir.id} | PIR Display ID: #{@pir.display_id} | " \
        "Ticket ID: #{@pir.ticket_id} | Granted by: #{@shared_by&.email || 'Unknown'} (ID: #{@shared_by&.id}) | " \
        "Sharer User IDs: #{new_sharer_ids.join(', ')} | Count: #{new_sharer_ids.size} | " \
        "Timestamp: #{Time.current.iso8601}"
      )
    end

    def send_share_emails(sharer_ids, shared_by)
      # Send email notifications via Sidekiq (similar to share_ticket_with_users pattern)
      PostIncidentReportNotifier.send_with_sidekiq(
        :send_pir_share_email,
        pir_id: @pir.id,
        user_id: shared_by&.id || Account.current.system_user_from_cache.id,
        shared_user_ids: sharer_ids,
        email_content: @params[:email_content]
      )
    end
  end
end
