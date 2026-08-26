# frozen_string_literal: true

module Approval
  module Record
    class Associations
      APPROVABLE_SCOPE_BY_TYPE = {
        'Helpdesk::Ticket' => :tickets,
        'Itil::Change' => :itil_changes,
        'Pom::PurchaseOrder' => :purchase_orders,
        'ApprovalModuleMapping' => :approval_module_mappings,
        'Helpdesk::PostIncidentReport' => :post_incident_reports,
        'JourneyRequestActivity' => :journey_request_activities
      }.freeze

      def initialize(response: [], placeholders: {})
        @approvals = response.map { |x| x.deep_symbolize_keys }
        @placeholders = placeholders
      end

      def users
        return @approval_users if defined?(@approval_users)
        user_ids = []
        @approvals.each do |approval|
          user_ids << approval[:member_id] << approval[:user_id] << approval[:delegatee_id]
          user_ids << approval[:remark].last.dig(3, :delegatee_id) if approval[:delegatee_id].nil? && approval[:remark].is_a?(Array) && approval[:remark].last.is_a?(Array) && approval[:remark].last[3].is_a?(Hash)
        end
        user_ids << @placeholders[:last_approver_id]
        @approval_users = Account.current.all_users.where(id: user_ids.uniq.compact).includes(:avatar).index_by(&:id)
      end

      def approvables
        return @approvable_hash if defined?(@approvable_hash)
        @approvable_hash = {
          'Helpdesk::Ticket' => [],
          'Itil::Change' => [],
          'Pom::PurchaseOrder' => [],
          'ApprovalModuleMapping' => [],
          'Helpdesk::PostIncidentReport' => [],
          'JourneyRequestActivity' => []
        }
        @approvals.each { |approval| @approvable_hash[approval[:approvable_type]] << approval[:approvable_id] if approval.present? }
        @approvable_hash.each do |key, val|
          @approvable_hash[key] = Account.current.send(APPROVABLE_SCOPE_BY_TYPE[key]).where(id: val).index_by(&:id) if val.present?
        end
        @approvable_hash
      end
    end
  end
end
