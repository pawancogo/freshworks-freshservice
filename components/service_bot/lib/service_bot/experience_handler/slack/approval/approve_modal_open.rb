# frozen_string_literal: true

class ServiceBot::ExperienceHandler::Slack::Approval::ApproveModalOpen
  include ServiceBot::ExperienceHandler::Slack::Approval::ApprovalMetadata
  def initialize(params:)
    @params = params
  end

  def call
    open_approval_modal
  end

  private

  def open_approval_modal
    {
      "type": 'VIEW_UPDATE',
      "view": SlackBlockKitBuilder.new(params: template_params, template: :approve_modal).render
    }
  end
end
