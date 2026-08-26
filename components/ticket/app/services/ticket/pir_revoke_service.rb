# frozen_string_literal: true

module Ticket
  class PirRevokeService
    include Ticket::Concerns::PirSharersCentralPublisher

    attr_reader :pir, :sharer_ids, :errors, :status

    def initialize(pir:, sharer_ids:)
      @pir = pir
      @sharer_ids = sharer_ids
      @errors = {}
      @status = nil
      @removed_users_info = []
    end

    def call
      revoke_sharers
      self
    end

    def success?
      @errors.empty?
    end

    private

    def revoke_sharers
      @revoked_by = User.current
      sharers_relation = @pir.sharers.where(user_id: @sharer_ids)
      loaded_sharers = sharers_relation.includes(:user).to_a

      return set_not_found_error if loaded_sharers.empty?

      extract_sharer_info(loaded_sharers)
      perform_delete(sharers_relation)
      post_revoke_actions
    rescue => e
      handle_revoke_error(e)
    end

    def set_not_found_error
      @errors[:errors] = 'One or more sharers not found'
      @status = :not_found
    end

    def extract_sharer_info(loaded_sharers)
      @removed_users_info = loaded_sharers.map { |s| { id: s.user_id, name: s.user&.name } }
    end

    def perform_delete(sharers_relation)
      ActiveRecord::Base.transaction do
        sharers_relation.delete_all
      end
    end

    def post_revoke_actions
      return unless @removed_users_info.any?

      publish_sharer_activity(
        model_changes: { pir_sharers: { removed: @removed_users_info } },
        action: 'revoke',
        count: @removed_users_info.size
      )
      log_successful_revoke
    end

    def log_successful_revoke
      revoked_user_ids = @removed_users_info.map { |u| u[:id] }
      Rails.logger.info(
        "PIR Sharers Revoked | PIR ID: #{@pir.id} | PIR Display ID: #{@pir.display_id} | " \
        "Ticket ID: #{@pir.ticket_id} | Revoked by: #{@revoked_by&.email || 'Unknown'} (ID: #{@revoked_by&.id}) | " \
        "Revoked User IDs: #{revoked_user_ids.join(', ')} | Count: #{revoked_user_ids.size} | " \
        "Timestamp: #{Time.current.iso8601}"
      )
    end

    def handle_revoke_error(error)
      @errors[:errors] = "Failed to revoke access: #{error.message}"
      @status = :unprocessable_entity
      Rails.logger.error(
        "PIR Sharers Revoke Failed | PIR ID: #{@pir.id} | Revoked by: #{@revoked_by&.id} | " \
        "Error: #{error.message}"
      )
    end
  end
end
