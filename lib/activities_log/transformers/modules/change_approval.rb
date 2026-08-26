# frozen_string_literal: true

module ActivitiesLog
  module Transformers
    module Modules
      module ChangeApproval
        include ActivitiesLog::Transformers::Modules::Approval

        PEER_RESPONDED = 'peer_responded'

        def change_approval_transformer(activity)
          approval_object_changes = activity[:content][:changes]
          approval_type = approval_object_changes[:approval_type]
          change_status_token = approval_object_changes[:change_status_token] || approval_object_changes[:state]
          parallel_approval_activity = show_parallel_approval_activities?(activity[:content][:misc_changes])
          if parallel_approval_activity
            # do not generate activity for other approvers if approved/rejected
            return if skip_approval_update_activity?(approval_object_changes, change_status_token&.last, activity[:content][:misc_changes])

            translation_key = 'approval_activities'
            group_name = activity[:content][:approval_set_name]
          else
            translation_key = 'change_activities'
            group_name = nil
          end
          if approval_status_updated?(approval_object_changes, change_status_token)
            approval_transformed_data = status_change_activity(change_status_token.last, approval_object_changes, translation_key, parallel_approval_activity, group_name, approval_type)
          elsif approval_object_changes[:remainder]
            approval_transformed_data = I18n.t("#{translation_key}.approval.remainder", link: generate_link( type: :user, name: approval_object_changes[:member_name].last, id: approval_object_changes[:member_id].last ), name: group_name )
          elsif approval_type_updated?(approval_type, change_status_token)
            approval_transformed_data = I18n.t('change_activities.approval.updated',
              link: generate_link(type: :user, name: approval_object_changes[:member_name].last, id: approval_object_changes[:member_id].last),
              approval_type: I18n.t("itil.ticket.approvals.#{Itil::Approval::APPROVAL_TYPE_NAMES_BY_KEY[approval_type.last]}"))
          end

          approval_transformed_data
        end

        def status_change_activity(new_status, approval_object_changes, translation_key, parallel_approval_activity, group_name, approval_type)
          new_status = (new_status.to_s.eql?('requested') && approval_type.present?) ? 'requested_with_type' : new_status
          member_link = generate_link( type: :user, name: approval_object_changes[:member_name].last, id: approval_object_changes[:member_id].last )
          if approval_object_changes.key?(:delegatee)
            delegatee_content = I18n.t("#{translation_key}.approval.delegatee", link: member_link)
            delegatee_content.prepend(' ') if parallel_approval_activity
          else
            delegatee_content = ''
          end
          approval_type_text = approval_type ? I18n.t("itil.ticket.approvals.#{Itil::Approval::APPROVAL_TYPE_NAMES_BY_KEY[approval_type.last]}") : ''
          I18n.t("#{translation_key}.approval.#{new_status}", link: member_link, name: group_name, delegatee: delegatee_content, approval_type: approval_type_text)
        end

        def skip_approval_update_activity?(approval_object_changes, status, misc_changes)
          approval_object_changes.key?(:status) && status.to_s.eql?('requested') || (misc_changes.present? && misc_changes[:parent_initiated_status_change])
        end

        def approval_type_updated?(approval_type, change_status_token)
          approval_type && (change_status_token.blank? || change_status_token.last != PEER_RESPONDED)
        end

        def approval_status_updated?(approval_object_changes, change_status_token)
          !approval_object_changes[:remainder] && change_status_token && change_status_token.last != PEER_RESPONDED
        end
      end
    end
  end
end
