# frozen_string_literal: true
class FieldFinder::TicketsController < ApiApplicationController
  include DefaultLocaleConcern
  include FieldFinderConcern

  def fetch_choices
    params[:field_type] = CommonConstants::FIELD_TYPES_BY_ID[params[:field_type]]
    module_klass = self.class.send(params[:field_type])
    render_choices(module_klass)
  end    

  private

  def allowed_to_access?
    return true if super
    # As fetch_choices API can accessible only with manage_tickets privilage but now we are allowing ticket creation even if agent has no manage_ticket privilage
    # so added this check to allow the access in the case if agent don't have manage_tickets privilage
    private_api? && api_current_user.privilege?(:helpdesk_actions)
  end

  def validate_params
    params[:module_type] = :ticket
    render_errors({:field_type => "Invalid field type"}) unless (CommonConstants::FIELD_TYPES_BY_ID.has_key? params[:field_type])
  end

  def self.custom_field
    FieldFinder::CustomFinder::Ticket
  end
end