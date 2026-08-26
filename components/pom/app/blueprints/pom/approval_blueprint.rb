# frozen_string_literal: true

class Pom::ApprovalBlueprint < ApplicationBlueprint
  view :approval_index do

    fields :id, :user_id, :approval_type, :level_id, :updated_at
    field :approval_status_hash, name: :approval_status
    field :delegatee_token
    field :member do |obj|
      {
          member_name: obj.member.name,
          member_token: obj.generate_jwt_token,
          member_id: obj.member_id
      }
    end
    field :response_details do |approval, options|
      approvable = options[:approvable]
      approver_details = approvable.find_approver_details_hash_for_approval(approval, approvable)
      {
          first_response: approver_details[:first_response] ? Pom::ApprovalResponseBlueprint.render_as_hash(approver_details[:first_response], {view: :approval_index}) : nil,
          last_response: approver_details[:last_response] ? Pom::ApprovalResponseBlueprint.render_as_hash(approver_details[:last_response], {view: :approval_index}) : nil,
          response_time: approver_details[:response_time] ? approver_details[:response_time] : nil,
          first_responder: approver_details[:first_responder] ? approver_details[:first_responder] : nil
      }
    end
    field :latest_remark do |obj|
      if obj.remark.to_a.empty?
        ""
      else
        obj.remark[-1][1]
      end
    end
  end
end
