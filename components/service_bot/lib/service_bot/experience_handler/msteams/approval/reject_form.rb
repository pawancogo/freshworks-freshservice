# frozen_string_literal: true

class ServiceBot::ExperienceHandler::Msteams::Approval::RejectForm
  include ServiceBot::ExperienceHandler::Msteams::Approval::ApprovalMetadata
  def initialize(params:, errors: false)
    @params = params
    @errors = errors
  end

  def call
    open_approval_form
  end

  private

  def open_approval_form
    ServiceBot::Actions::MessagePayloadFactory.new(template_params: template_values, template: :reject_form).task_fetch_payload
  end

  def template_values
    @errors ? template_params.merge(error: true) : template_params
  end
end
