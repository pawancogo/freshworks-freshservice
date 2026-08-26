# frozen_string_literal: true

class Support::V2::TicketsController < Support::V2::BaseController
  include ::Bot::NoteMethods
  include Support::Tickets::NewMethods
  include Support::Tickets::CreateMethods
  include Support::Tickets::BusinessRulesMethods
  include ::BusinessRules::ModelHelper
  include Itil::ApprovalHelperMethods
  include ArchivalConcern
  include StrongParams::Ticket
  include Support::Tickets::ShareTicketMethods
  include Support::Itam::CiValidationChecks

  before_action :redirect_to_helpdesk?, only: [:show], if: :ticket_accessible_in_helpdesk?
  before_action :can_create?, only: [:create]
  before_action :validate_mandatory_fields, only: [:create]
  before_action :can_view?, only: [:show, :notes, :close, :add_people, :update, :children, :parent, :csat_response, :add_csat_response]
  before_action :change_current_workspace, :load_csat_survey_result, only: [:csat_response]
  before_action :ticket_accessible_without_share?, :ticket_archived?, only: [:add_people, :remove_sharer]
  before_action :can_reply?, only: [:add_note] # Check with PO/QA on business logic
  before_action :can_associate_asset?, only: [:user_assets]
  before_action :validate_sharer_ids, only: [:add_people]
  before_action(only: [:update, :close, :add_people]) do
    br_params = params.deep_dup
    br_params.permit!['helpdesk_ticket'].delete('sharer_ids') if action_name == 'add_people'
    validate_business_rules(:requester, :edit_form, br_params, :helpdesk_ticket, ticket)
  end

  before_action :parent_ticket, :verify_ticket_permission , :load_request, :valid_parent_child_association, only: [:get_approver_details]
  before_action_for_account :validate_workspace_from_params, only: [:new], mode: :itsm
  before_action_for_account :validate_contact_and_client, only: [:create], mode: :msp
  before_action :validate_workspace_id, only: [:create]
  before_action_for_account :validate_portal_default_workspace_id, only: [:create], mode: :itsm, if: -> { Account.current.multiple_portals_itsm_enabled? }
  before_action_for_account :set_portal_params, only: [:create], mode: :itsm
  before_action :run_ci_validation_checks, only: [:create], if: :ci_validation_required?

  PER_PAGE_RECORDS = 10
  ARCHIVED_LOAD_LEGO_OBJECT = [:show]

  # GET /support/v2/tickets/new
  def new
    begin
      render_response(payload: ticket_json)
    rescue => e
      Rails.logger.info("Exception raised inspect - #{e.inspect}, backtrace- #{e.backtrace}")
    end
  end

  # POST /support/v2/tickets
  def create
    begin
      if create_ticket(need_captcha: !logged_in?)
      render_response(payload: ticket.as_blueprint(view: :support_create),
                      status: :created)
    else
      render_response(payload: { error: formatted_ticket_creation_errors }, status: :unprocessable_entity)
    end
    rescue => e
      Rails.logger.info("Exception raised, create ticket inspect - #{e.inspect}, backtrace- #{e.backtrace}")
    end
  end

  # PUT /support/v2/tickets/:display_id
  def update
    whitelist_ticket_params
    validate_ticket(ticket) if Account.current.ticket_custom_lookup?
    if ticket.errors.empty? && ticket.update_ticket_attributes(params[:helpdesk_ticket])
      render_response(payload: ticket.as_blueprint(view: :support_create))
    else
      render_response(payload: { error: ticket.errors }, status: :unprocessable_entity)
    end
  end

  # GET /support/v2/tickets/:id
  def show
    approver_visible = params[:approver_visible_fields] == 'true'
    render_response(payload: Support::Tickets::ShowService.call(ticket: ticket, mobile_request: is_native_mobile?,
      include_ri_attachments: old_mobile_version?, approver_visible_fields: approver_visible))
  end

  def csat_response
    response = Csat::SurveyService.call(action: :survey_response, params: { survey_id: @survey_result.ss_survey_id, response_id: @survey_result.ss_response_id, language: current_user.language })
    return render_response(payload: { success: false }) if response.key?(:success)
    render_response(payload: response)
  end

  def add_csat_response
    return render_response(payload: { success: false }) if ticket.archive_ticket? # for archived ticket, portal response is not possible
    response_id = params[:result_id]
    survey_id = params[:survey_id]
    survey_result = nil
    # Redis mutex pairs with Karafka::Csat::ResponseUpdateService so portal and
    # survey_serv cannot both insert a survey_result for the same ticket (FS-378590).
    csat_lock_key = Redis::RedisKeys::SURVEY_RESPONSE_CREATION % {
      account_id:  ticket.account_id,
      display_id:  ticket.display_id,
      survey_id:   survey_id,
      response_id: response_id
    }
    begin
      BaseRedis.with_lock(csat_lock_key, ::Csat::Constants::SURVEY_LOCK_TTL_SECONDS) do
        survey_result = ticket.survey_results.find_by('response_data LIKE ?', "%survey_id:%#{survey_id}%response_id:%#{response_id}%")
        unless survey_result # ignore if survey result is already created via response consumer
          survey_result = SurveyResult.create_for_support_portal(ticket, survey_id, response_id)
          ticket.survey_trigger_info = (ticket.survey_trigger_info || {}).merge(requester_responded: true)
          ticket.schema_less_ticket.update_columns(text_tc05: ticket.schema_less_ticket.text_tc05)
        end
      end
    rescue BaseRedis::LockAcquiredError
      # Consumer currently holds the lock and is creating the row with score data.
      # Poll until the lock is released, then read back the row it created.
      sleep(::Csat::Constants::SURVEY_LOCK_POLL_INTERVAL) while BaseRedis.locked?(csat_lock_key)
      survey_result = ticket.survey_results.find_by('response_data LIKE ?', "%survey_id:%#{survey_id}%response_id:%#{response_id}%")
    end
    return render_response(payload: { success: false }) unless survey_result
    render_response(payload: SurveyResultBlueprint.render_as_hash(survey_result, view: :survey_recently_rated_user, root: :survey_result), status: :created)
  end

  def business_rules
    workspace = workspace_data(params[:workspace_id])
    render_response(payload: {
      business_rules: business_rules_json(:ticket, params[:form_type], workspace_id: params[:workspace_id]),
      user: contact_details,
      workspace: workspace ? current_workspace_data(workspace) : {},
      systemData: {portal: current_portal&.id.to_s}})
  end

  def workspace_data(display_id)
    current_account.workspaces.find_by(display_id: display_id)
  end

  # GET /support/v2/tickets/:id/notes
  def notes
    render_response(payload: notes_json)
  end

  # POST /support/v2/tickets/:id/note
  def add_note
    if create_note
      render_response(payload: @note.as_blueprint(view: :support), status: :created)
    else
      render_response(payload: @note.errors, status: :unprocessable_entity)
    end
  end

  # POST /support/v2/tickets/:id/close
  def close
    if ticket.update(status: ::Ticket::TicketField::TicketStatus::CLOSED)
      render_response(payload: ticket.as_blueprint(view: :support_ticket_close))
    else
      render_response(payload: ticket.errors, status: :unprocessable_entity)
    end
  end

  # PUT /support/v2/tickets/:id/add_people
  def add_people
    if add_people_service.call
      response_hsh = {
        cc_emails: ticket.cc_emails,
        dropped_emails: add_people_service.dropped_emails_list,
        added_emails: add_people_service.added_emails,
        removed_emails: add_people_service.removed_emails,
        added_sharers: add_people_service.added_sharers
      }
      render_response(payload: response_hsh)
    else
      render_response(payload: ticket.errors, status: :unprocessable_entity)
    end
  end

  # DELETE /support/v2/tickets/:id/sharers/:sharer_id
  def remove_sharer
    sharer_subscription&.destroy!
    head :no_content
  end

  # GET /support/v2/tickets
  def index
    render_response(payload: list_payload)
  end

  # GET /support/v2/tickets/:display_id/children
  def children
    child_tickets_json = minor_tickets_json
    child_tickets_json.concat(minor_archived_tickets_json) if Account.current.ticket_archival?
    render_response(payload: child_tickets_json)
  end

  # GET /support/v2/tickets/:display_id/parent
  def parent
    render_response(payload: major_ticket_json)
  end

  # GET /support/v2/tickets/user_assets
  def user_assets
    render_response(payload: Support::V2::Tickets::UserAssets.new(params, request).call)
  end
  
  def get_approver_details
    if Account.current.approvals_writes_to_service? || @child_ticket.approvals.present?
      approvers_details = get_approver_details_v2(@child_ticket)
      render_response(payload: approvers_details)
    else
      render_response(payload: {})
    end
  end
  
  private

  def load_request
    @child_ticket ||= current_account.tickets.visible.find_by(id: params[:child_id])
  end
  
  def parent_ticket
    @parent_ticket = current_account.tickets.visible.find_by(display_id: params[:id])
  end

  def sharer_subscription
    @_sharer_subscription ||= ticket.sharer_subscriptions.find_by(user_id: params[:sharer_id])
  end

  def valid_parent_child_association
    if @child_ticket.minor_ticket?
      access_denied unless @parent_ticket.id == @child_ticket.major_ticket_id
    end
  end
  
  def verify_ticket_permission
    access_denied unless current_user.has_customer_ticket_permission?(@parent_ticket)
  end

  # filters that renders or redirects
  def require_login
    return check_portal_scope(:anonymous_tickets) if action.in?([:new, :create, :business_rules])
    super
  end

  def redirect_to_helpdesk?
    render_response(payload: { redirect: true, location: helpdesk_ticket_url(params[:id]) },
                    redirect_url: helpdesk_ticket_url(params[:id]))
  end

  def can_create?
    if ::Account.current.multiple_portals_itsm_enabled?
      is_inaccessible_portal = (current_user.present? && !can_user_access_portal?(current_portal))
      render_invalid_portal_requester_error if is_inaccessible_portal || !allowed_to_create_ticket?
    else
      unprocessable_entity(message: { requester: [t('helpdesk.tickets.views.invalid_requester')] }) unless allowed_to_create_ticket?
    end
  end

  def render_invalid_portal_requester_error
    unprocessable_entity(message: { mandatory: [t('helpdesk.tickets.views.invalid_portal_requester')] })
  end

  def can_view?
    return if action == :add_people
    forbidden unless current_user.has_customer_ticket_permission?(ticket)
  end

  def can_reply?
    forbidden unless current_user.customer_ticket_reply_permission?(ticket: ticket)
  end

  def can_associate_asset?
    forbidden unless portal_features.include?(:cmdb) and
    Helpdesk::TicketField.is_attach_ci_visible?(current_account)
  end
  # filters that renders or redirects

  def ticket
    return @ticket if @ticket.present?
    @ticket = current_account.tickets.visible.from_non_archived_workspaces.from_portal_workspaces.find_by(display_id: params[:id]) || load_archived_ticket(params[:id])
    @ticket = Helpdesk::Archived::Ticket.load_archived_associations(@ticket.display_id) if @ticket && @ticket.is_a?(Helpdesk::Archived::Ticket) && ARCHIVED_LOAD_LEGO_OBJECT.include?(action)
    raise ActiveRecord::RecordNotFound unless @ticket
    @ticket
  end

  def load_archived_ticket(tkt_id)
    return unless current_account.ticket_archival?
    archived_entry = current_account.archived_tickets.from_non_archived_workspaces.from_portal_workspaces.find_by(display_id: tkt_id)
    Helpdesk::Archived::Ticket.get_sudo_archived_object(archived_entry) if archived_entry
  end

  def load_csat_survey_result
    @survey_result = ticket.survey_results.find_by(id: params[:result_id])
    raise ActiveRecord::RecordNotFound unless @survey_result
  end

  # JSON Responses
  def notes_json
    ticket.as_blueprint(view: :support_show_notes, notes_limit: params[:limit],
                        offset: params[:offset])['notes']
  end

  def minor_tickets_json
    ticket.minor_tickets.includes(:ticket_status).as_blueprint(view: :support_archived)
  end

  def minor_archived_tickets_json
    ticket.minor_archived_tickets.as_blueprint(view: :support_archived)
  end

  def major_ticket_json
    ticket.major_ticket? ? {} : major_ticket.as_blueprint(view: :support_archived)
  end

  def major_ticket
    Account.current.ticket_archival? ? ticket.major_ticket || ticket.major_archived_ticket : ticket.major_ticket
  end

  # JSON Responses

  # Services
  def add_people_service
    @_add_people_service ||=
      Support::Tickets::AddPeopleService.new(ticket: ticket, params: params)
  end
  # Services

  # FILTER METHODS - START
  def list_payload
    {
      filter_list: ::Ticket::TicketsFilter.customer_filters_view,
      sort_list: sort_list, # order by
      sort_type_list: ::Ticket::TicketsFilter.sort_order_fields_options, # order_by_type
      tickets: tickets[:list].as_blueprint(filter_options),
      meta: page_meta(tickets[:list]),
      departments: department_map,
      workspaces: tickets[:tickets_workspaces]
    }
  end

  def tickets
    @tickets ||= Support::TicketList.new(filter_params).perform
  end

  def filter_params
    {
      filter: params[:wf_filter] || ::Ticket::TicketsFilter::SELECTOR_NAMES.key('all_tickets'),
      requested_by: params[:requested_by],
      order_by: params[:wf_order] || ::Ticket::TicketsFilter::DEFAULT_PORTAL_SORT,
      order_type: params[:wf_order_type] || ::Ticket::TicketsFilter::DEFAULT_PORTAL_SORT_ORDER,
      start_date: params[:start_date],
      end_date: params[:end_date],
      sort_list: sort_list.collect { |i| i[:id].to_sym },
      department_map: department_map,
      workspace_map: workspace_map,
      page: page,
      per_page: per_page
    }
  end

  # bluerint options
  def filter_options
    { view: :support_index, is_dept_head: User.current.department_head?}
  end

  def sort_list
    @_sort_list ||= ::Ticket::TicketsFilter.customer_order_by
  end

  def department_map
    @_department_map ||= begin
      if User.current.department_head?
        User.current.departments
        .select('itil_departments.id, itil_departments.name')
        .each_with_object({}) { |dept, hash| hash[dept.id] = dept.name }
      end
    end
  end

  def workspace_map
    @_workspace_map ||= begin
      User.current.workspaces.select('workspaces.display_id, workspaces.name').each_with_object({}) { |ws, hash| hash[ws.display_id] = ws.name } if User.current.ticket_workspace_head?
    end
  end
  # FILTER METHODS - END

  def render_business_rule_error
    render_response(payload: {error: @br_err_msg}, status: :unprocessable_entity)
  end

  def ticket_accessible_in_helpdesk?
    agent_qualify_for_day_pass? && ticket.accessible_in_helpdesk?(current_user) && !preview?
  end

  def agent_qualify_for_day_pass?
    (current_user.agent? && !qualify_for_day_pass?) || current_user.day_pass_granted_on
  end

  def ticket_accessible_without_share?
    return if current_user.support_ticket_accessible_without_share?(ticket)
    forbidden
  end

  def ticket_archived?
    return if load_archived_ticket(params[:id]).blank?

    forbidden
  end

  def validate_sharer_ids
    return true unless current_account.features_included?(:requester_share_tickets) && params.dig(:helpdesk_ticket, :sharer_ids).present?
    sharer_ids = params[:helpdesk_ticket][:sharer_ids].split(',').map(&:strip).map(&:to_i)
    users_scoper = WorkspaceStrategies::Scoper::Base.new(mod: :associated_users, workspace: @ticket.workspace).call
    if users_scoper.where(id: sharer_ids).count != sharer_ids.length
      render_response(payload: { error: 'invalid_users' }, status: :unprocessable_entity)
    elsif (sharer_ids.length + @ticket.sharer_subscriptions.count) > TicketConstants.max_email_count
      render_response(payload: { error: 'max_limit_exceeded' }, status: :unprocessable_entity)
    elsif share_with_department_users?
      validate_share_users_department(sharer_ids)
    end
  end

  def render_add_people_error(error_type)
    render_response(payload: { error: error_type }, status: :unprocessable_entity)
  end

  # this validates workspace id from query params and checks if workspace field is accessible to user
  def validate_workspace_from_params
    return if !params[:workspace_id] || params[:workspace_id].eql?(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID.to_s) || (workspace_field.dig('editable_in_portal') && workspace_field.dig('visible_in_portal'))
    flash[:error] = I18n.t('portal.forbidden')
    render_response(status: :forbidden, redirect_url: '/support/tickets/new')
  end

  def validate_workspace_id
    workspace_id = params.dig(:helpdesk_ticket, :workspace_id)
    return if workspace_id.blank?
    workspace = current_account.workspaces_from_cache_by_display_ids[workspace_id.to_i]
    return if workspace && (Workspace.fetch_accessible_workspace_ids.include?(workspace_id.to_i))
    unprocessable_entity(message: { mandatory: [invalid_workspace_id_message] })
  end

  def validate_portal_default_workspace_id
    ws_id = params.dig(:helpdesk_ticket, :workspace_id)
    portal = Portal.current_or_main
    invalid_ws = !portal.all_workspaces_mapped? && !portal.workspace_display_ids.include?(ws_id.to_i)
    invalid_default_ws = ws_id.to_s != portal.first_mapped_ws_id.to_s
    return unless invalid_ws || (invalid_default_ws && !Helpdesk::TicketField.show_ws_field?)
    unprocessable_entity(message: { mandatory: [invalid_workspace_id_message] })
  end

  def invalid_workspace_id_message
    CustomTranslate.by_strategy('js_translations.workspace.validation.invalid_workspace_id')
  end

  def validate_mandatory_fields
    return if mandatory_field_validator.valid?
    unprocessable_entity(message: {mandatory: [I18n.t('closure_rules.ticket_errors.mandatory_fields')]})
  end

  def mandatory_field_validator
    ::Support::TicketMandatoryFieldValidator.new(params: params[:helpdesk_ticket])
  end

  def allowed_permit_action?
    action_name.eql?('update')
  end

  def change_current_workspace
    ticket.workspace.make_current
  end

  def permit_cname
    'helpdesk_ticket'
  end
  alias_method :nscname, :permit_cname

  # old mobile version should not support attachments at requested item level
  # new mobile version only contain request_item_attachments in params so we should support attachments
  def old_mobile_version?
    return false unless is_native_mobile? # web request
    params[:request_item_attachments].present? ? false : true
  end

  def validate_contact_and_client
    contact_delegator = Support::Delegator::TicketContactDelegator.new(requester_email: params[:helpdesk_ticket][:email])
    render_response(payload: { error: contact_delegator.errors }, status: :unprocessable_entity) and nil unless contact_delegator.valid?
  end

  def formatted_ticket_creation_errors
    ticket.portal_access_error.present? ? { mandatory: [ticket.portal_access_error] } : ticket.errors
  end
end
