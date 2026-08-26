module SupportTicketControllerMethods

  include Ticket::TicketActions
  include Cmdb::LocationsHelper

  def show # possible dead code
    @ticket = current_account.tickets.find_by_param(params[:id], current_account)
    unless can_access_support_ticket?
      access_denied
    else
      respond_to do |format|
        format.html
      end
    end
  end

  def new
    respond_to do |format|
      format.html { set_portal_page :submit_ticket }
    end
  end

  def create
    # The below json is valid for iPhone app version 1.0.0 and Android app update 1.0.3
    # Once substantial amout of users have upgraded from these version, we need to remove
    #  1. json format in create method in lib/support_ticket_controller_method.rb
    #  2. is_native_mobile? check in create method in lib/helpdesk/ticket_actions.rb
    # Dummy log
    if create_the_ticket(!logged_in?)
      respond_to do |format|
        format.html {
          flash.keep(:notice)
          flash[:notice] = create_ticket_flash_message
          redirect_to redirect_url
        }
        format.json {
          render json: {success: true}
        }
        format.nmobile {
          render json: {success: true}
        }
      end
    else
      logger.debug "Ticket Errors is #{@ticket.errors}"
      respond_to do |format|
        format.html {
          @params = fetch_params
          set_portal_page :submit_ticket
          render action: :new
        }
        format.nmobile {
          render json: { failure: true, errors: @ticket.errors }.to_json
        }
      end
    end
  end

  def can_access_support_ticket?
    @ticket && (privilege?(:manage_tickets) || (current_user && (@ticket.requester_id == current_user.id || current_user.ticket_department_access?(@ticket) || current_user.shared_ticket?(@ticket))))
  end

  def visible_ticket?
    !(@ticket.spam || @ticket.deleted)
  end

  def show_survey_form
    render partial: "/support/shared/survey_form" if customer_survey_required?
  end

  def customer_survey_required?
    can_access_support_ticket? && current_account && current_account.features_included?(:surveys) && @ticket.closed? && !@ticket.is_merged_ticket
  end

  def check_email
    render json: { user_exists: false, user_departments: {}, workspace_id: resolve_for_unknown_user } and return if current_user.blank?

    item = current_account.user_emails.user_for_email(params[:v])

    depts_hash = {}
    item.departments.each { |dept| depts_hash.merge!({ dept.id => dept.name }) } if item && !item.departments.blank?

    workspace_id = resolve_workspace_id(item)

    respond_to do |format|
      format.json { render json: { user_exists: !item.nil?, user_departments: depts_hash, workspace_id: workspace_id } }
    end
  end

  # Determines the correct workspace ID based on the current user and contact item
  def resolve_workspace_id(item)
    return resolve_for_logged_in_user(item) if current_user && item
    return resolve_for_logged_in_user_new_email if current_user
  end

  # Handles workspace resolution for logged-in users when the contact item is present
  def resolve_for_logged_in_user(item)
    return unless current_user_workspace
    # If the item is present in the same workspace as current user, return the current user's workspace; else return nil
    return current_user_workspace.display_id if current_user_workspace == item.client
    nil
  end

  # Handles workspace resolution for logged-in users entering a new email
  def resolve_for_logged_in_user_new_email
    return unless current_user_workspace
    # If the current user has a workspace with email domains, check if the email domain matches any of them
    # Else, check if the email domain matches any other client
    if current_user_workspace.email_domains.present?
      return current_user_workspace.display_id if current_user_workspace.email_domains.include?(email_domain)
    elsif !domain_matches_any_client?(email_domain)
      return current_user_workspace.display_id
    end
    nil
  end

  # Gets current user’s workspace ID or falls back to default
  def current_user_workspace
    current_user.member_workspaces.first
  end

  # Handles workspace resolution for unknown/guest users
  def resolve_for_unknown_user
    contact = Account.current.users.find_by(email: params[:v])
    matching_id = matching_workspace_id_for_portal(email_domain, contact)

    # If matching_id is present, return it; otherwise, resolve the workspace id to which it should fall back to
    return matching_id if matching_id.present?

    fallback_workspace_id unless domain_matches_any_client?(email_domain)
  end

  # Finds workspace ID where the email domain matches the configured client email domains in current support portal
  def matching_workspace_id_for_portal(email_domain, contact = nil)
    return contact.client.display_id if contact.present? && current_portal_workspaces.include?(contact.client)
    current_portal_workspaces.find { |client| client.email_domains.include?(email_domain) }&.display_id
  end

  def current_portal_workspaces
    @current_portal_workspaces ||= current_portal.workspaces.active_workspaces
  end

  # Finds workspace IDs where the email domain matches the configured client email domains
  def matching_workspace_ids_for(email_domain)
    Client.active_workspaces
          .filter_map { |client| client.display_id if client.email_domains.include?(email_domain) }
  end

  # Extracts domain part from the passed email parameter
  def email_domain
    params[:v].to_s.split('@').last
  end

  # Returns the default client id if more than one client exists without domain mapping in the current portal
  # else returns the first client without domain mapping, returns nil if no clients without domain mapping exist
  def fallback_workspace_id
    clients_without_domain_mapping = current_portal_workspaces.filter_map do |client|
      client.display_id if client.email_domains.blank?
    end
    (clients_without_domain_mapping.size > 1) ? Workspace::PRIMARY_WORKSPACE_DISPLAY_ID : clients_without_domain_mapping.first
  end

  def domain_matches_any_client?(email_domain)
    domain_obj = Account.current.helpdesk_permissible_domains.find_by(domain: email_domain)
    domain_obj && domain_obj.workspace.active?
  end

  def autocomplete_for_requesters
     # items = ActiveRecord::Base.connection.execute("select id,name from itil_departments where name like '%#{params[:v]}%' and id in (
     #  select department_id from itil_department_users where user_id = #{params[:user_id]} )").to_h
     user =  (params[:user_id].to_i != 0) ?
                current_account.users.find_by(id: params[:user_id]) :
                current_account.user_emails.user_for_email(RailsFullSanitizer.sanitize(params[:email_id]))
     items = user ? user.departments.select("itil_departments.id, itil_departments.name")
                 .where("itil_departments.name like ? ","%#{params[:v]}%"): nil
     result_arr = []
     items.each { |item| result_arr.push({id: item.id, value: item.name}) }
     r = {results: result_arr}
     respond_to do |format|
       format.json { render json: r }
     end
  end

  def get_requester_cis
    render_requester_cis(:ticket, params['mobile_request'].present?)
  end

  def get_all_cis
    render_all_cis_with_fields(:ticket)
  end

  def search_assets_mobile
    # Mobile only endpoint: search assets by Name, Asset Tag and Serial Number field only
    # sort attributes are not supported as of now in search context "assets_lookup_search" - need to get this done from search team
    params[:sSearch].present? ? render_search_assets : (render json: JSON.generate({ errors: "sSearch params can't be blank" }))
  end

   private

    def check_email_scoper # possible dead code
      current_account.all_users
    end

    def fetch_params
      return params unless params.dig("helpdesk_ticket", "ticket_body_attributes", "description_html")
      # To avoid reflected xss - we assign sanitized description
      # Sanitizing when description is not sanitized during error in validation
      params["helpdesk_ticket"]["ticket_body_attributes"]["description_html"] = sanitize_description_html
      params
    end

    def sanitize_description_html
      begin
        Helpdesk::HtmlSanitizer.clean(@ticket.description_html)
      rescue StandardError
        @ticket.description_html.encode!('UTF-8', invalid: :replace, replace: '')
      end
    end

    def create_ticket_flash_message
      if params[:dropped_cc_emails].present?
        message = [I18n.t(:'flash.portal.tickets.create.success_cc_drop')]
        message << h(params[:dropped_cc_emails])
        message.join("<br/>")
      else
        I18n.t(:'flash.portal.tickets.create.success')
      end
    end
end
