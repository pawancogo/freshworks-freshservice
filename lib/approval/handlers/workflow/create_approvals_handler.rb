# frozen_string_literal: true

module Approval
  module Handlers
    module Workflow
      class CreateApprovalsHandler < ApplicationService
        attr_accessor :params, :parent_obj, :options, :client, :act_hash, :members
        def initialize(params:, parent_obj:, options: {}, client:)
          @params = params
          @parent_obj = parent_obj
          @options = options
          @client = client
          @act_hash = params[:act_hash] || {}
          @system_changes = params[:system_changes] || {}
        end

        def call
          response = client.create_workflow_approvals(request_params)
          return response unless parent_obj.class.name.eql?('Itil::Change') && parent_obj.owner && response.success?
          Itil::Notifier.send_with_sidekiq(:notify_change_agent_on_cab_submit,
                                           EmailNotification::SUBMIT_CHANGE_TO_CAB, parent_obj, members.pluck(:name))
          response
        end

        private

        def request_params
          {
            member_ids: valid_member_ids,
            user_id: params[:user_id],
            delegatee_mapping: delegatee_mapping,
            approval_type: (act_hash[:approval_type].presence || Approval::Record::Base::APPROVAL_TYPE_ID_BY_KEY[:everyone]).to_i,
            email_body: act_hash[:email_body],
            email_subject: act_hash[:email_subject],
            default_template: default_template,
            email_from: email_from,
            auto_approvers: params[:auto_approvers] || [],
            wf_event_id: params[:wf_event_id],
            approval_group_name: approval_group_name,
            approvable_info: {
              id: parent_obj.id,
              type: parent_obj.class.to_s,
              responder_id: parent_obj.try(:responder_id),
              display_id: parent_obj.try(:display_id),
              workspace_id: parent_obj.try(:workspace_id),
              group_id: parent_obj.try(:group_id),
              onboarding: parent_obj.try(:onboarding?),
              status: parent_obj.try(:status),
              priority: parent_obj.try(:priority)
            },
            system_changes: {
              actor: {
                type: @system_changes[:actor]&.type,
                id: @system_changes[:actor]&.id,
                name: @system_changes[:actor]&.name
              },
              rule: @system_changes[:rule] || {}
            }
          }
        end

        def delegatee_mapping
          params[:member_ids].each_with_object({}) do |member_id, mapping_hash|
            mapping_hash[member_id.to_s] = Itil::Delegation.current_delegation(member_id).try(:delegatee_id)
          end
        end

        def valid_member_ids
          @members = Account.current.users.where(id: params[:member_ids].map(&:to_i))
          members.ids
        end

        def default_template
          act_hash[:default_template].nil? ? nil : act_hash[:default_template].to_s
        end

        def approval_group_name
          Account.current.parallel_approvals? ? act_hash[:group_name] : nil
        end

        def email_from
          act_hash[:email_from].nil? ? nil : act_hash[:email_from].to_s
        end
      end
    end
  end
end
