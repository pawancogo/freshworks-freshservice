# frozen_string_literal: true

class ServiceBot::ExperienceHandler::Slack::Approval::RejectModalOpen
  include ServiceBot::ExperienceHandler::Slack::Approval::ApprovalMetadata
  def initialize(params:, errors: false)
    @params = params
    @errors = errors
  end

  def call
    open_approval_modal
  end

  private

  def open_approval_modal
    {
      "type": 'VIEW_UPDATE',
      "view": SlackBlockKitBuilder.new(params: template_params, template: :reject_modal).render
    }
  end
end
