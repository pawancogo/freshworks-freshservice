# frozen_string_literal: true

module Ticket
  # Shared validation methods for PIR sharers across Create and Destroy actions
  module PirSharersSharedValidation
    private

    attr_accessor :parsed_sharer_ids

    def validate_sharer_ids_format
      return if sharer_ids.blank?

      ids = sharer_ids.split(',').map(&:strip)
      if ids.empty? || ids.any? { |id| id !~ /^\d+$/ }
        errors.add(:sharer_ids, 'Invalid sharer IDs format', code: :invalid_format)
      else
        @parsed_sharer_ids = ids.map(&:to_i).uniq
      end
    end

    def validate_users_exist
      return if parsed_sharer_ids.blank? || errors.any?

      existing_ids = account.users.where(id: parsed_sharer_ids).ids
      missing_ids = parsed_sharer_ids - existing_ids

      return unless missing_ids.any?

      errors.add(:sharer_ids, "User IDs not found: #{missing_ids.join(', ')}", code: :not_found)
    end

    # Check if number of sharers in the request exceeds per-call limit (50)
    # Applicable to both Create and Destroy operations
    def validate_max_sharers_per_call
      return unless parsed_sharer_ids&.length && parsed_sharer_ids.length > PirSharersConstants::MAX_SHARERS_PER_CALL

      errors.add(:sharer_ids, "Maximum #{PirSharersConstants::MAX_SHARERS_PER_CALL} sharers can be processed in one call",
                 code: :max_limit_exceeded)
    end

    # Memoized helper to categorize users into agents and requesters
    def categorized_user_ids
      @categorized_user_ids ||= begin
        agent_ids, requester_ids = account.users.where(id: parsed_sharer_ids)
                                    .partition(&:agent?).map { |arr| arr.map(&:id) }
        { agent_ids: agent_ids, requester_ids: requester_ids }
      end
    end
  end
end
