class Itil::FieldTemplatesController < ApplicationController
  include Itil::FieldTemplatesHelper
  include Itil::FieldTemplateHelperMethods
  before_action :validate_path, :set_selected_tab, :set_current_workspace, :check_user_workspace
  verify_workspace_access! mod: :ticket_fields

  def hide_ticket_type
    Helpdesk::TicketField.remove_ticket_type_visibility_key(current_account)
    Helpdesk::TicketField.find_by(field_type: "default_ticket_type", account_id: current_account.id).update(
        visible_in_portal: false, editable_in_portal: false, required_in_portal: false) # directly fetching using class to avoid unnecessary eager loading
    render body: "success"
  end

  protected

  def set_selected_tab
    @selected_tab = :admin
  end

  private

  def validate_path
    # /ws/<ws_id>/admin/templates/form_fields redirected to /ws/<ws_id>/admin/templates
    # /itil/templates/form_fields redirected to /itil/templates
    redirect_to resource_locator('field_templates', :index) if env['PATH_INFO'].eql?(resource_locator('field_templates', :form_fields))
  end
end
