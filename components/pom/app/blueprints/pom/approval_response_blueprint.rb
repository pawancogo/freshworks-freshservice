# frozen_string_literal: true

class Pom::ApprovalResponseBlueprint < ApplicationBlueprint
  view :approval_index do
    fields :approval_type, :member_id
    field :approval_status_hash, name: :approval_status
    include_view :skeleton
    field :member_name do |obj|
      obj.member.name
    end
  end
end
