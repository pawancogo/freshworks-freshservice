# frozen_string_literal: true
class FieldFinder::ContactsController < ApiApplicationController
  include DefaultLocaleConcern
  include FieldFinderConcern

  skip_before_action :check_privilege, :verify_authenticity_token
  before_action :verify_authenticity_token, unless: :public_request?

  def fetch_choices
    module_klass = self.class.send(:custom_field)
    render_choices(module_klass)
  end

  private

  def validate_params
    render_errors({field: 'Field is Not visible'}) if (User.current.nil? || User.current.customer?) && !Account.current.contact_form.public_contact_fields_from_cache.detect { |field| field.id == params[:field_id] }.visible_in_portal
  end

  def self.custom_field
    FieldFinder::CustomFinder::Contact
  end

  def public_request?
    current_user.nil?
  end
end
