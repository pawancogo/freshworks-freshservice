# frozen_string_literal: true

module Channel
  module Approvals
    module ApprovableSyncHelper
      def approval_chain_request(approvable_id, wf_event_id = nil, status = 1, approvable_type = 'Helpdesk::Ticket')
        {
          approval_chain: {
            id: 1,
            approvable_id: approvable_id,
            approvable_type: approvable_type,
            approval_sets: [approval_set_base_attributes(wf_event_id, status)],
            status: status
          },
          approval: approval_base_attributes(approvable_id, wf_event_id, status, approvable_type)
        }
      end

      def approval_set_base_attributes(wf_event_id, status)
        {
          id: 1,
          status: status,
          wf_event_id: wf_event_id
        }
      end

      def approval_base_attributes(approvable_id, wf_event_id, status, approvable_type)
        {
          id: 1,
          approvable_id: approvable_id,
          approvable_type: approvable_type,
          approval_set_id: 2,
          approval_status: 0,
          approval_token: 'test token',
          approval_type: 1,
          created_at: '2025-04-19T20:36:17Z',
          delegatee_id: nil,
          last_reminded_at: nil,
          level_id: 1,
          member_id: 10,
          product_id: nil,
          remark: nil,
          triggered_at: '2025-04-19T20:36:17Z',
          updated_at: '2025-04-19T20:36:17Z',
          user_id: 1
        }
      end
    end
  end
end
