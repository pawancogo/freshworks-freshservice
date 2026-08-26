# frozen_string_literal: true
class ApprovalModuleMappingDrop < BaseDrop
  include Rails.application.routes.url_helpers

  def subject
    @source.subject
  end

  def type
    'ApprovalModuleMapping'
  end
end
