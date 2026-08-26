# frozen_string_literal: true
module UserPermissionConcern
  extend ActiveSupport::Concern
  include RenderRequestConcern

  def validate_agent_and_contact_privilege
    render_request_error(:access_denied, 403) unless can_manage_agent_and_contact?
  end

  private

  def can_manage_agent_and_contact?
    current_user.privilege?(:manage_agents) && current_user.privilege?(:manage_contacts)
  end
end
