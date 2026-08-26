# frozen_string_literal: true
# added dummy controller we can use this to extend the v1 logic for freshdesk service catalog iframe routes.
class FdIntegrationController < Catalog::RequestItemsController
  include Freshdesk::IframeHelperMethods
  include LookupFields::HandlerMethods
  include Cmdb::LocationsHelper
  skip_before_action :check_privilege, only: [:find_availability, :location_hierarchy, :lookup_choices]
  before_action :validate_fd_auth, only: [:location_hierarchy]

  def location_hierarchy
    render json: location_tree(current_account.cmdb_locations.arrange(order: :name)).to_json
  end

  def business_rules_user_details
    render json: user_details_for_business_rules(Account.current.all_users.find_by(email: params[:user_email]))
  end

  def lookup_choices
    field_options = load_field_options
    search_results = lookup_datasource(field_options, RailsFullSanitizer.sanitize(params[:q]))
    render json: search_results
  end

  private

  def load_field_options
    case params[:module]
    when 'service_catalog'
      item = catalog_item_user_scoper(current_user).select([:id, :version, :service_form_id]).find_by(id: params[:item_id])
      return item.all_lookup_fields.detect { |f| f.name == params[:field_name] }&.field_options || {}
    else
      return {}
    end
  end

  def catalog_item_user_scoper(user)
    user ? catalog_item_scoper.visible_to_user(user) : catalog_item_scoper
  end

  def catalog_item_scoper
    current_account.catalog_items.active
  end

  def user_details_for_business_rules(user)
    return {} unless user
    { user: stringify_values(user.as_blueprint(view: :support_business_rules)) }
  end

  def validate_fd_auth
    head :unauthorized and return nil if params['Authorization'].blank?
    verify_auth
  end

  def render_response(data)
    render json: data
  end
end
