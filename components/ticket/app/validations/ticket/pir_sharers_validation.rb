# frozen_string_literal: true

module Ticket
  # rubocop:disable Cop/CopDisableFinder, Zeitwerk/Naming
  class PirSharersValidation < ApiValidation
    def self.call(params, action, pir)
      case action
      when 'create'
        Create.new(params, action, pir)
      when 'destroy'
        Destroy.new(params, action, pir)
      when 'index'
        Index.new(params, action, pir)
      else
        raise ArgumentError, "Unknown action: #{action}"
      end
    end

    class Create < ApiValidation
      include Ticket::PirSharersSharedValidation

      def initialize(request_params, action, pir)
        @action = action
        @pir = pir
        @account = Account.current
        @params = request_params
        @parsed_sharer_ids = nil # Cache parsed IDs
        super(request_params, pir)
      end

      # ====================
      # VALIDATION ORDER: Input validations first, then business logic
      # ====================
      validates :sharer_ids, required: true, data_type: { rules: String, allow_nil: false }
      validates :email_content, data_type: { rules: String }, custom_length: { maximum: ApiConstants::MAX_LENGTH_TEXT }

      validate :validate_sharer_ids_format
      validate :validate_max_sharers_per_call
      validate :validate_users_exist

      validate :validate_pir_published
      validate :validate_max_pir_sharers
      validate :validate_workspace_access
      validate :validate_restricted_group_access

      private

      attr_accessor :sharer_ids, :email_content, :pir, :account

      def validate_pir_published
        return if pir.published?

        errors.add(:pir, 'PIR must be in published state', code: :unprocessible_entity)
      end

      # Check if adding these sharers would exceed the per-PIR limit
      def validate_max_pir_sharers
        return if parsed_sharer_ids.blank? || errors.any?

        existing_count = pir.sharers.count
        new_count = parsed_sharer_ids.length

        return unless (existing_count + new_count) > PirSharersConstants::MAX_SHARERS_PER_PIR

        errors.add(:sharer_ids, "Maximum #{PirSharersConstants::MAX_SHARERS_PER_PIR} sharers allowed per PIR. Current: #{existing_count}",
                   code: :max_limit_exceeded)
      end

      # FAIL-FAST: Check workspace access for restricted workspaces only
      # Non-restricted workspace: Any agent or requester can be shared
      # Restricted workspace: Requesters blocked, agents must be workspace members
      def validate_workspace_access
        return if parsed_sharer_ids.blank? || errors.any?
        return unless pir.workspace&.restricted?

        validate_requesters_workspace_access
        validate_agents_workspace_access
      end

      def validate_requesters_workspace_access
        requester_ids = categorized_user_ids[:requester_ids]
        return if requester_ids.blank?

        errors.add(:sharer_ids, "Requester IDs #{requester_ids.join(', ')} cannot access PIRs in restricted workspaces",
                   code: :access_denied)
      end

      def validate_agents_workspace_access
        agent_ids = categorized_user_ids[:agent_ids]
        return if agent_ids.blank?

        agents_with_access = WorkspacePrivilege
          .where(account_id: account.id, user_id: agent_ids, workspace_id: pir.workspace_id)
          .pluck(:user_id)
        agents_without_access = agent_ids - agents_with_access
        return if agents_without_access.blank?

        errors.add(:sharer_ids, "Agent IDs #{agents_without_access.join(', ')} do not have access to this restricted workspace",
                   code: :access_denied)
      end

      # FAIL-FAST: Check restricted group access for all users - optimized batch query
      # Requesters: Blocked from all restricted groups (they can't be in agent_groups)
      # Agents: Must be members of the ticket's restricted group via agent_groups table
      def validate_restricted_group_access
        return if parsed_sharer_ids.blank? || errors.any? || !restricted_group_enabled?

        validate_requesters_group_access
        validate_agents_group_access
      end

      def validate_requesters_group_access
        requester_ids = categorized_user_ids[:requester_ids]
        return if requester_ids.blank?

        errors.add(:sharer_ids, "Requester IDs #{requester_ids.join(', ')} cannot access PIRs in restricted groups",
                   code: :access_denied)
      end

      def validate_agents_group_access
        agent_ids = categorized_user_ids[:agent_ids]
        return if agent_ids.blank?

        agents_with_access = AgentGroup
          .where(account_id: account.id, user_id: agent_ids, group_id: pir.ticket.group_id)
          .pluck(:user_id)
        agents_without_access = agent_ids - agents_with_access
        return if agents_without_access.blank?

        errors.add(:sharer_ids, "Agent IDs #{agents_without_access.join(', ')} do not have access to this restricted group",
                   code: :access_denied)
      end

      def restricted_group_enabled?
        account.secret_groups_enabled? &&
          pir.ticket&.group_id.present? &&
          pir.ticket.group&.restricted?
      end
    end

    class Destroy < ApiValidation
      include Ticket::PirSharersSharedValidation

      def initialize(request_params, action, pir)
        @action = action
        @pir = pir
        @account = Account.current
        @params = request_params
        @parsed_sharer_ids = nil # Cache parsed IDs
        super(request_params, pir)
      end

      # ====================
      # VALIDATION ORDER: Input validations first, then business logic
      # ====================
      validates :sharer_ids, required: true, data_type: { rules: String, allow_nil: false }

      validate :validate_sharer_ids_format
      validate :validate_max_sharers_per_call
      validate :validate_users_exist

      private

      attr_accessor :sharer_ids, :pir, :account
    end

    class Index < ApiValidation
      def initialize(request_params, action, pir)
        @action = action
        @pir = pir
        @params = request_params
        # CRITICAL: Pass allow_string_param = true for query/route params
        super(request_params, pir, true)
      end

      # Sorting parameters validation
      validates :order_by, custom_inclusion: { in: PirSharersConstants::ALLOWED_ORDER_BY }

      # Search parameter validation
      validates :q, data_type: { rules: String }

      # Fields parameter validation (custom)
      validate :validate_fields_format

      private

      attr_accessor :page, :per_page, :order_by, :order_type, :q, :fields, :pir

      def validate_fields_format
        return if fields.blank?

        requested_fields = fields.split(',').map(&:strip)

        invalid_fields = requested_fields - PirSharersConstants::ALLOWED_FIELDS
        return unless invalid_fields.any?

        errors.add(:fields, "Invalid fields: #{invalid_fields.join(', ')}. Allowed fields are: #{PirSharersConstants::ALLOWED_FIELDS.join(', ')}",
                   code: :invalid_value)
      end
    end
    # rubocop:enable Cop/CopDisableFinder, Zeitwerk/Naming
  end
end
