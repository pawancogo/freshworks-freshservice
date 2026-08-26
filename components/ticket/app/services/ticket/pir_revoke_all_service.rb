# frozen_string_literal: true

module Ticket
  # Service to revoke all sharers for a PIR
  # Used for:
  # 1. Explicit revoke-all API call (DELETE /api/_/tickets/:ticket_id/post-incident-reports/:post_incident_report_id/sharers/all)
  # 2. Auto-revocation when PIR state changes from published to draft (auto_revoked: true)
  class PirRevokeAllService
    include Ticket::Concerns::PirSharersCentralPublisher

    attr_reader :pir, :revoked_by, :errors, :revoked_count

    def initialize(pir:, revoked_by: nil, auto_revoked: false)
      @pir = pir
      @revoked_by = revoked_by || User.current
      @auto_revoked = auto_revoked
      @errors = {}
      @revoked_count = 0
      @removed_users_info = []
    end

    def call
      revoke_all_sharers
      self
    end

    def success?
      @errors.empty?
    end

    private

    def revoke_all_sharers
      sharers = @pir.sharers.includes(:user).to_a
      return if sharers.empty?

      extract_sharer_info(sharers)
      perform_bulk_delete(sharers)
      post_revoke_actions(sharers)
    rescue => e
      handle_revoke_error(e)
    end

    def extract_sharer_info(sharers)
      @removed_users_info = sharers.map { |s| { id: s.user_id, name: s.user&.name } }
    end

    def perform_bulk_delete(sharers)
      ActiveRecord::Base.transaction do
        @pir.sharers.delete_all
        @revoked_count = sharers.size
      end
    end

    def post_revoke_actions(sharers)
      publish_grouped_activity if @removed_users_info.any?
      log_successful_revoke(sharers.map(&:user_id))
    end

    def log_successful_revoke(revoked_user_ids)
      Rails.logger.info(
        "PIR All Sharers Revoked | PIR ID: #{@pir.id} | PIR Display ID: #{@pir.display_id} | " \
        "Ticket ID: #{@pir.ticket_id} | Revoked by: #{@revoked_by&.email || 'System'} (ID: #{@revoked_by&.id || 'N/A'}) | " \
        "Revoked User IDs: #{revoked_user_ids.join(', ')} | Count: #{@revoked_count} | " \
        "Auto Revoked: #{@auto_revoked} | Timestamp: #{Time.current.iso8601}"
      )
    end

    def handle_revoke_error(error)
      @errors[:errors] = "Failed to revoke all sharers: #{error.message}"
      Rails.logger.error(
        "PIR All Sharers Revoke Failed | PIR ID: #{@pir.id} | Revoked by: #{@revoked_by&.id || 'System'} | " \
        "Error: #{error.message}"
      )
    end

    # Publishes grouped activity for all removed sharers in a single event
    # Includes revoke_all flag to distinguish from individual revoke
    # Includes auto_revoked flag when triggered by PIR state change
    def publish_grouped_activity
      model_changes = {
        pir_sharers: {
          removed: @removed_users_info,
          revoke_all: true
        }
      }
      model_changes[:pir_sharers][:auto_revoked] = true if @auto_revoked

      publish_sharer_activity(
        model_changes: model_changes,
        action: @auto_revoked ? 'auto_revoke' : 'revoke_all',
        count: @removed_users_info.size
      )
    end
  end
end
