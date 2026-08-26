# frozen_string_literal: true
class ApprovalModuleMappingBlueprint < ApplicationBlueprint
  view :polymorphic_associated_skeleton do
    field :approval_status
    field :iris_notification_subject
  end

  view :support_approvals do # for accessibility portal approval list
    field :subject
    field :type do |obj|
      obj.central_v2_target
    end
  end
end
