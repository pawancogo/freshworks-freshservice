# frozen_string_literal: true

class ServiceBot::ExperienceHandler::Msteams::Approval::ApproveForm
  include ServiceBot::ExperienceHandler::Msteams::Approval::ApprovalMetadata
  def initialize(params:)
    @params = params
  end

  def call
    open_approval_form
  end

  private

  def open_approval_form
    ServiceBot::Actions::MessagePayloadFactory.new(template_params: template_params, template: :approve_form).task_fetch_payload
  end
end
