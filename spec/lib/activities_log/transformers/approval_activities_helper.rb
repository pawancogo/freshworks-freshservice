# frozen_string_literal: true
module ActivitiesLog
  module Transformers
    module ApprovalActivitiesHelper
      def construct_approval_set_activity_response(changes, action, approvals_version: 1, module_type: 'ticket')
        response = {
                     'links': [],
                     'data': [
                        {
                          'actor': { 'id': @agent.id, 'name': @agent.name, 'type': '0' },
                          'timestamp': 3.days.ago.to_f,
                          'object': {
                           'type': module_type,
                           'id': 1
                          },
                          'account_id': '1',
                          'content': {
                            'actor_name': @agent.name,
                            'child_id': 11,
                            'changes': {
                              'model_changes': changes,
                              'misc_changes': {
                                'approvals_version': approvals_version
                              }
                            },
                            'properties': {
                              'name': 'test approval set'
                            }
                          },
                          'action': "approval_set_#{action}"
                        }
                     ]
        }
        JSON.parse(response.to_json)
      end

      def construct_approval_chain_activity_response(config_type: 1, approvals_version: 1, module_type: 'ticket')
        response = {
                     'links': [],
                     'data': [
                        {
                          'actor': { 'id': @agent.id, 'name': @agent.name, 'type': '0' },
                          'timestamp': 3.days.ago.to_f,
                          'object': {
                           'type': module_type,
                           'id': 1
                          },
                          'account_id': '1',
                          'content': {
                            'actor_name': @agent.name,
                            'child_id': 11,
                            'changes': {
                              'model_changes': {
                                'config_type': [((config_type + 1) % 4) + 1, config_type]
                              },
                              'misc_changes': {
                                'approvals_version': approvals_version
                              }
                            }
                          },
                          'action': "approval_chain_update"
                        }
                     ]
        }
        JSON.parse(response.to_json)
      end

      def approval_set_changes(status: 0)
        changes = {
          status: [nil, status]
        }
        approver_changes = [{
          id: 1,
          name: 'John'
        }]
        if Itil::Approval::APPROVAL_TOKEN_BY_KEY[status].eql?(:requested)
          changes.merge!({ config_type: [nil, 1], approvers_added: approver_changes, name: ['test approval set 1', 'test approval set'] })
        elsif Itil::Approval::APPROVAL_TOKEN_BY_KEY[status].eql?(:cancelled)
          changes[:approvers_cancelled] = approver_changes
        end
        changes
      end
    end
  end
end
