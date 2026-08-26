# frozen_string_literal: true

module Karafka
  module Approval
    class ApprovalSetCreateAndUpdateService < SyncService
      include Karafka::Approval::ApprovalCommonServices

      APPROVABLE_SCOPE_BY_TYPE = {
        'Helpdesk::Ticket' => :tickets,
        'Itil::Change' => :itil_changes
      }.freeze

      attr_reader :approval_set, :approval, :approval_chain, :approvable_type
      def call
        @approval_set = ::Approval::Set::Base.call(response: model)
        @approvable_type = associations.dig('approval_chain', 'approvable_type')
        @approval_chain = ::Approval::Chain::Base.call(response: associations['approval_chain']) if parallel_approvals_enabled?(approvable_type)
        @approval = ::Approval::Record::Base.call(response: transform_current_approval_model) if model['current_approval'].present?
        update_approvable_status
      end

      def update_approvable_status
        approvable = fetch_approvable
        return if approvable.nil?

        # For PIRs, skip Karafka processing entirely since Channel API handles it synchronously with approval_chain.status
        # This prevents race conditions where individual approval_set status events could incorrectly override the correct chain status
        if approvable.is_a?(Helpdesk::PostIncidentReport)
          Rails.logger.info('KARAFKA ApprovalSetCreateAndUpdateService - SKIPPING PIR: PIR approvals are handled by Channel API only')
          return
        end

        # For other approvables, use parallel_approvals flag to determine behavior
        sync_approval_status_to_approvable(approvable)

        return unless can_process_wf_resumption?

        Rails.logger.info("current approval_set: #{@approval_set.inspect}, approval_set model_changes: #{model_changes.inspect}")
        wf_resumption_handler = ::Workflow::Approval::ResumptionHandler.new(approvable, associations['approval_chain'], @approval&.member_id)
        wf_resumption_handler.process_resumption_event
      end

      %w[approval_set_update approval_set_create].each do |event_name|
        define_method("#{event_name}?") do
          event.eql?(event_name)
        end
      end

      def fetch_approvable
        return approval.approvable if approval.present?
        approvable = associations['approval_chain']['approvable_type'].constantize.find_by(id: associations['approval_chain']['approvable_id'])
        Rails.logger.info("Approvable Not Found for Account #{Account.current.id}, id:: #{associations['approval_chain']['approvable_id']}") if approvable.nil?
        approvable
      end

      private

      def sync_approval_status_to_approvable(approvable)
        use_parallel_approvals = parallel_approvals_enabled?(approvable_type)
        new_status = use_parallel_approvals ? approval_chain.status : approval_set.status
        status_changed = new_status != approvable.approval_status
        should_update = excluded_from_upsert?(approvable_type) || !use_parallel_approvals

        approvable.set_approval_status(new_status, approval) if status_changed && should_update
      end

      def transform_current_approval_model
        approvable_type = associations.dig('approval_chain', 'approvable_type')
        approvable_id = associations.dig('approval_chain', 'approvable_id')
        model['current_approval']['approval_status'] = model['current_approval']['status']
        model['current_approval']['approvable_type'] = approvable_type
        model['current_approval']['approvable_id'] = approvable_id
        model['current_approval']
      end

      def can_process_wf_resumption?
        return false if APPROVABLES_EXCLUDED_FROM_WF.any? { |klass| klass == @approvable_type }

        Account.current.parallel_approvals? && approval_set_update? && model_changes['status'].present?
      end
    end
  end
end
