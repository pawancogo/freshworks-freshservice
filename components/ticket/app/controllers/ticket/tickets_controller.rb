class Ticket::TicketsController < Ticket::ApplicationController
  include Redis::TicketsRedis
  include Ticket::AdjacentTickets
  include Ticket::TicketActions
  include Helpdesk::TagMethods
  include EmberCloudFilesHelper
  include Ticket::TicketConcern
  include Ticket::TableViewMethods
  include Board::BoardViewMethods
  include Itil::EmailCommands
  include ClosureRulesErrorsHelper
  include Ticket::TicketFilterMethods
  include PersonalisedColumnsViewConcern
  include Board::BoardViewConcern
  include ::Ticket::TicketListMethods
  include Helpdesk::Utils::LocaleMethods
  include Ticket::QuickUpdatesConcern
  include Itil::PermissibleMethods
  include TpcrHelperMethods
  include AdjacentItemsHelperMethods
  include Ticket::TicketPrivateApiMethods
  include PredictiveIntelligence::Freddy
  include PredictiveIntelligence::Constants
  include Helpdesk::CannedResponsesHelper
  include Ticket::ApiTicketHelper
  include TicketFieldsValidation
  include ::Ticket::TicketCommonMethods
  include Ticket::AssociatedAssetsHelper
  include Dashboard::Search::QueryHelper
  include SearchHelper
  include Itil::RedisKeys
  include Itil::OthersRedis
  include DataVersion::ETag
  include DataVersion::ControllerCaching
  include BusinessRules::ModelHelper
  include ArchivalConcern
  include Ticket::MajorIncidentConcern
  include Workspace::MoveWsHelper
  include FreshmarketerConcern
  include GettingStarted::AccountOnboardingConcern
  include InterstellarIntentConcern
  include ::Search::ListErrorMethods
  include Ticket::TicketObjectLoader
  include Ticket::MspTicketConcern
  include Freddy::FreddyCopilotMetricsConcern
  include ::TimeTracking::AutoStartUtil

  COPILOT = Freddy::CopilotConstants

  helper_method :sanitize_data

  around_replica_for(actions: %i[index filtered_index show])

  before_action :route_not_found, only: [:fetch_drop_down_values, :set_view_preference, :quick_assign,
    :quick_action, :filtered_index, :fetch_all_ws_status], unless: :private_api?, prepend: true
  # Need to validate whether to restrict the `associate_impacted_services` and `replace_asset` endpoints.
  # We can restrict the existing endpoints if they are not being reused, by adding them to the following list.
  before_action :validate_itam_powered_from_device42, only: [:associate_assets, :associated_assets, :detach_asset], prepend: true
  before_action :disable_notification, if: -> { disable_notification? }
  after_action :enable_notification, if: -> { disable_notification? }
  before_action :validate_properties_params, only: [:properties]
  before_action(only: [:acknowledge]) do |c|
    c.requires_feature :oncall_scheduling
  end
  before_action :check_xla_feature_flag, only: [:score]
  before_action :api_set_locale, only: [:index, :api_form_fields, :activities, :show, :update, :properties, :api_association_fields, :detected_language, :user_preferences, :score]
  before_action :validate_translation_ux_edit!, only: [:detected_language, :user_preferences]
  before_action only: [:user_preferences] do
    Ticket::TranslationUx::ApiValidations.validate_user_preferences_params!(params, ticket: @item)
  end

  before_action :sanitize_params_for_ember, :archived_view?, only: [:index]
  before_action :set_locale, only: [:filtered_index, :fetch_drop_down_values, :quick_assign, :quick_action, :load_miniature_ticket_details, :mappings, :fetch_all_ws_status]
  before_action :clear_cached_ticket_filters, only: [:index], if: -> { private_index_action? && !count_only? && !ember_custom_cache? }
  before_action :load_cached_ticket_filters, :add_requester_filter, only: [:filtered_index], unless: :custom_search?
  before_action :load_ticket_filter, only: [:index, :filtered_index], if: -> { (private_index_action? && !ember_custom_search?) || !custom_search? }
  # TODO: cache filter params in redis can be removed once ember details page went live
  before_action :cache_filter_params, only: [:filtered_index, :index], if: :cache_filter_params?
  before_action :check_export_status, only: [:export], if: -> { params[:filter_name].eql?('archived_tickets') }
  before_action :validate_export_params, :sanitize_export_params, :set_date_filter, only: [:export]
  before_action :validate_export_privilege, only: [:export]
  before_action :set_default_filter, only: [:filtered_index, :export], if: -> { current_action?('export') || ( current_action?('filtered_index') && custom_search? ) }
  # TODO: adjacent ticket list keys storage in redis can be removed once ember details page went live
  after_action  :set_adjacent_items, only: [:filtered_index, :index], if: :set_adjacent_items?
  before_action :ticket_permission?, only: [:destroy, :activities, :csat_response, :associated_problem,
    :link_problem, :unlink_problem, :associated_change, :unlink_change, :link_change,
    :replace_asset, :associated_assets, :acknowledge, :unarchive, :score]
  before_action :parse_filter_params, only: [:filter]
  before_action :validate_search_params, :sanitize_search_params, only: [:filter]
  before_action :ci_assoc_via_api, only: [:create, :update]
  before_action :load_personalised_columns, if: -> { current_action?('filtered_index') || private_index_action? }
  before_action :validate_sync, only: [:filtered_index]
  before_action_for_account :validate_move_ws, only: [:move_workspace, :move_ws], mode: :itsm
  before_action_for_account :validate_move_ws_for_msp, only: [:move_workspace, :move_ws], mode: :msp
  before_action :sanitize_view_pref_params, only: [:set_view_preference]
  skip_before_action :check_privilege, if: :ember_or_native_mobile_show?
  skip_before_action :before_load_object, :load_object, :after_load_object, only: [:index, :create, :filtered_index, :api_form_fields, :fetch_drop_down_values, :set_view_preference, :delete_forever, :empty_trash, :spam_multiple, :unspam_multiple, :close_multiple, :assign_multiple, :agent_groups, :export, :filter, :delete_multiple, :restore_multiple, :execute_scenario, :pick_up, :move_workspace, :fetch_all_ws_status, :api_association_fields, :intelligent_assign_multiple]
  before_action :valid_parent_ticket?, :child_ticket_creation_allowed?, :child_ticket_creation_allowed_in_it_ws?, :associate_parent_attachments, if: :create_child_ticket?
  before_action_for_account :validate_workspace_for_child_ticket, if: :create_child_ticket?, mode: :msp
  before_action :valid_child_ticket?, :parent_ticket_creation_allowed?, :parent_ticket_creation_allowed_in_it_ws?, :set_render_options_for_create_parent_ticket, if: :create_parent_ticket?
  before_action_for_account :validate_workspace_for_parent_ticket, if: :create_parent_ticket?, mode: :msp
  before_action :assign_requested_for, only: [:create, :update, :properties]
  before_action :map_values_to_ids, only: [:create, :update, :properties]
  before_action(only: [:create]) do |c|
    c.validate_business_rules :agent, :new_form, params_with_ci, nscname, @item, false, nil, { render: true, api_layer: private_ember_create_or_update? } unless c.skip_business_rule?
  end
  before_action(only: [:update, :properties, :move_ws]) do |c|
    c.validate_business_rules :agent, :edit_form, params_with_ci, nscname, @item, false, nil, { render: true, api_layer: private_ember_create_or_update?, current_action: action_name.to_sym } unless c.skip_business_rule?
  end
  before_action(only: [:quick_assign]) do |c|
    c.validate_business_rules :agent, :edit_form, convert_quick_assign_params, nil
  end
  before_action(only: [:quick_action]) do |c|
    c.validate_business_rules :agent, :edit_form, convert_quick_assign_params, nil, @item, false, nil, { render: true, api_layer: private_api? }
  end
  before_action :handle_validation_errors, only: [:create, :update, :properties]
  before_action(only: [:create, :update, :properties]) do |c|
    c.validate_closure_rules_for_ember @item, params[cname] if ember_or_native_mobile?
  end
  before_action :validate_pi_feature, only: [:fetch_freddy_suggestions, :suggestion_feedback]
  before_action :validate_route_iq_sync, only: [:intelligent_assign_multiple]
  before_action :bulk_actions_validation, only: [:delete_forever, :assign_multiple, :spam_multiple, :unspam_multiple, :close_multiple, :execute_scenario, :restore_multiple, :delete_multiple, :pick_up, :move_workspace, :intelligent_assign_multiple]
  before_action :assign_multiple_sanitization, only: [:assign_multiple]
  before_action :load_objects_for, only: [:spam_multiple, :unspam_multiple, :close_multiple, :assign_multiple, :delete_multiple, :restore_multiple, :execute_scenario, :delete_forever, :pick_up, :intelligent_assign_multiple]
  before_action :validate_scenario_and_tickets, only: [:execute_scenario]
  around_action :enqueue_bg_jobs_for_bulk_actions, only: [:close_multiple, :delete_multiple]
  before_action :cmdb_available?, only: ::Ticket::ApiTicketConstants::ALL_ASSET_ROUTES
  before_action :valid_service_request_type?, only: ::Ticket::ApiTicketConstants::UPDATE_ASSET_ROUTES
  before_action :validate_update_asset_params, only: [:associate_assets, :associate_impacted_services, :replace_asset, :detach_asset]
  before_action :load_adjacent_tickets, :verify_adjacent_ticket_id, only: [:adjacent_tickets]
  before_action :assign_protected, :delegator_validation, only: [:create, :update, :properties]
  before_action :validate_restore_item, only: [:restore]
  before_action :set_render_options, :collect_fields_to_push_to_ml, if: :private_ember_update_api?
  before_action :build_attachments, only: [:create, :update, :properties], if: :ember_or_native_mobile?
  before_action :verify_alert?, only: [:drop_notifications, :record_notifications]
  before_action :validate_already_acknowledged, only: [:acknowledge]
  before_action :validate_archived_ticket, only: [:unarchive]
  before_action :validate_move_ws_params, only: [:move_ws]
  before_action_for_account :sanitize_move_ws_params, mode: :itsm, only: [:move_ws]
  before_action_for_account :sanitize_move_ws_params_for_msp, mode: :msp, only: [:move_ws, :move_workspace]
  before_action :load_tickets_from_ids, only: [:move_workspace]
  before_action_for_account :validate_move_ws_ticket, mode: :msp, only: [:move_ws]
  before_action_for_account :validate_move_ws_tickets, mode: :msp, only: [:move_workspace]
  before_action :accessible_draft_workspace, only: [:create, :move_workspace]
  before_action_for_account :assign_workspace, mode: :msp, only: [:create]
  before_action :save_onboarding_progress, only: [:update], if: -> {
  (params[:status] == RESOLVED || params[:status] == CLOSED) && can_save_progress? }
  after_action :save_personalized_onboarding_progress, only: [:create, :quick_action]
  # this code will be removed soon while we are making the Onboarding Guide as a separate PLG service
  after_action :save_onboarding_progress, only: [:close], if: -> { can_save_progress? }
  around_action :enqueue_move_workspace_job, only: [:move_workspace]
  after_action :send_high_intent_activity_data, only: [:create], if: -> { intent_assignment_required? }
  after_action :set_first_time_visit_key, only: [:show, :update], if: -> { private_api? && can_auto_start_timer? && first_time_visit? } # this should happen after rendering the response.

  # render_etag should only be after api_set_locale filter, since ETag is constructed using locale
  render_etag(action_entity_map: { api_form_fields: Helpdesk::TicketField.name })
  # let other filtes run, this should always be the last filter.
  cached_response(action_entity_map: { api_form_fields: Helpdesk::TicketField.name })

  ARCHIVED_LOAD_LEGO_OBJECT = [:show, :unarchive]

  def index
    if private_api? && ember_view?
      count_only? ? fetch_count_from_es : render_private_api_index
    else
      render_public_api_index
    end
  end

  def unarchive
    archive_core_ticket = Archive::Core::Ticket.new({unarchived: true})
    tkt_unarchival_done = archive_core_ticket.unarchive_ticket(@item)
    tkt_unarchival_done ? head(:no_content) : render_errors(nil)
  end

  def build_ticket_status_attributes
    ticket_state = {}
    resolved_at = params[cname].delete(:resolved_at)
    closed_at = params[cname].delete(:closed_at)
    if params[cname][:status] == RESOLVED and !resolved_at.nil?
      ticket_state[:resolved_at] = resolved_at
    elsif params[cname][:status] == CLOSED and !closed_at.nil?
      ticket_state[:closed_at] = closed_at
      ticket_state[:resolved_at] = (resolved_at.nil? || resolved_at > closed_at) ? closed_at : resolved_at
    end
    ticket_state[:created_at] = params[cname][:created_at] if params[cname][:created_at].present?
    params[cname][:ticket_states_attributes] = ticket_state if ticket_state.present?
  end

  def create
    if !valid_after_ui_br_exclusion?
      format_error_options(@ticket_delegator)
      render_custom_errors(@ticket_delegator, true)
    else
      if @item.save_ticket
        @ticket = @item # Dirty hack. Should revisit.
        associate_parent if create_child_ticket?
        associate_child if create_parent_ticket?
        itil_ticket_changes if @ticket_delegator.present?
        render_response(@render_options)
        notify_cc_people @cc_emails[:cc_emails] unless @cc_emails[:cc_emails].blank? 
      else
        closure_rules_error = construct_closure_rules_error(@item, :apiv2_errors) unless ember_source?
        @item.errors.add(:closure_rules, closure_rules_error) if closure_rules_error.present?
        render_errors(@item.errors)
      end
    end
  end

  def eval_sr_business_rule
    @response_data = { requested_item_ids: business_rules_hidden_fields.reject { |_, v| v.include?('attachment_ids') }.keys }
    render "/response", status: :ok
  end

  def business_rules_hidden_fields
    req_catalog_items = run_show_hide_rules?(@item) ? @item.requested_catalog_items.where(id: params[:requested_item_ids]) : []
    req_catalog_items.each_with_object({}) do |rci, output|
      output[rci.id.to_s] = requested_item_hidden_fields(@item, rci, :agent)
    end
  end

  def attachment_list
    includes_hash = if Account.current.esm_doc_list_view_m1?
      { attachable: [:requested_item] }
    else
      { attachable: { requested_document: [:document_template, :requested_item] } }
    end
    attachments = @item.load_linked_attachments(params[:attachable_type], params[:requested_item_ids]).order(id: :desc).includes(:user, includes_hash)
    # Fetch additional record to check if "has_next" should be true
    attachments_batch = attachments.limit(per_page + 1).offset((page - 1) * per_page)
    meta = {
      'page' => page,
      'per_page' => per_page,
      'count' => attachments.length,
      'has_next' => attachments_batch.length > per_page
    }
    render_view(Helpdesk::AttachmentBlueprint, attachments_batch.first(per_page), 200, { view: :private_api, root: :attachments, meta: meta })
  end

  def update
    if !valid_after_ui_br_exclusion?
      format_error_options(@ticket_delegator)
      render_custom_errors(@ticket_delegator, true)
    else
      ActiveRecord::Base.transaction do
        if @item.update_ticket_attributes(params[cname])
          send_summary_logs
          send_resolution_notes_logs
          if private_ember_update_api?
            push_to_ml
            if params[:summary].present?
              event_type = COPILOT::SUMMARY_ACTIONS[:SUGGESTED_SUMMARY_ACCEPTED]
              context_type = COPILOT::CONTEXT_TYPES[:TICKET_SUMMARY]
              log_copilot_metrics(event_type: event_type, context_type: context_type, ticket_ids: Array(@item).map(&:display_id).join(','), extra_params: virtual_agent_extra_params)
              send_copilot_analytics(action: event_type, ticket: @item, context_type: context_type)
            end
            redirection_meta_for_ember
          end
          itil_ticket_changes if @ticket_delegator.present?
          @update_success = true
        else
          closure_rules_error = construct_closure_rules_error(@item, :apiv2_errors) unless ember_source?
          @item.errors.add(:closure_rules, closure_rules_error) if closure_rules_error.present?
          Rails.logger.error("ticket_update errors for account #{Account.current.id} - #{@item.errors.full_messages.inspect}")
          raise ActiveRecord::Rollback
        end
      end
      (!@update_success) ? render_errors(@item.errors) : render_response(@render_options)
    end
  end
  alias properties update

  def detected_language
    result = Ticket::DetectedLanguageService.new(ticket: @item, params: params, cname: cname).call
    Ticket::TranslationUx::ApiValidations.render_translation_ux_service_result(self, result)
  end

  def user_preferences
    result = Ticket::TicketUserPreferencesService.new(ticket: @item, params: params, cname: cname).call
    Ticket::TranslationUx::ApiValidations.render_translation_ux_service_result(self, result)
  end

  def list_reply_emails
    @response_data = {
      reply_emails: current_account.features_included?(:personalized_email_replies) ? current_account.reply_personalize_emails(current_user.name) : current_account.reply_emails,
      selected_reply_email: current_account.features_included?(:personalized_email_replies) ? @item.friendly_reply_email_personalize(current_user.name) : @item.selected_reply_email
    }
    render "/response", status: 200
  end

  def destroy
    @item.get_exclude_child_incidents = request.params["isExcludeChildIncidents"]
    @item.deleted = true
    @item.save
    head 204
  end

  def restore
    @item.deleted = false
    if @item.save
      head :no_content
    else
      render_errors(@item.errors)
    end
  end

  def show
    if @item && current_user.copilot_abilities_role?
      log_copilot_metrics(
        event_type: COPILOT::STS_ACTIONS[:ELIGIBLE_TICKET],
        context_type: COPILOT::CONTEXT_TYPES[:SIMILAR_INCIDENT_SUGGESTER],
        ticket_ids: @item.display_id.to_s
        )
    end
    private_show and return if private_api?
    render_show
  end

  def delete_forever
    if archived_ticket?
      SidekiqWorker.enqueue(Workers::ClearAllTrash, {display_ids: params[:ids].split(','), archived: true}) # Support bulk archived tickets delete in backend, even though it is not currently supported from UI
    else
      Helpdesk::Ticket.mark_as_trash!(params[:ids].split(','))
      SidekiqWorker.enqueue(Workers::ClearAllTrash, {})
    end
    render_bulk_action_response
  end

  def empty_trash
    Helpdesk::Ticket.mark_as_trash!
    SidekiqWorker.enqueue(Workers::ClearAllTrash, {})
    head 204
  end

  def set_view_preference
    current_user.update_columns(text_uc01: current_user.text_uc01.deep_merge(agent_preferences: { ticket_ui_preference: @view_preference }))
    head 204
  end

  def export_activities
    SidekiqWorker.enqueue(Itil::ActivityExport, { display_id: @item.display_id,
      human_display_id: @item.human_display_id, 
      since: (@item.created_at.to_f*1000).to_i, 
      before: (Time.now.utc.to_f*1000).to_i, 
      module_name: :ticket
    })
    head :ok
  end

  def list_problems
    item = permissible_problems.latest.includes(:itil_module_status)
    render_view(blue_print, item, 200, { view: :associated_problem, root: :problems})
  end

  def associated_problem
    item = @item.list_problems
    item.nil? ? (head 204) : render_view(blue_print, item, 200, { view: :associated_problem, root: :problem})
  end

  # :nocov:
  # This method was not used anymore after this PR change https://github.com/freshdesk/itildesk/pull/16937/files.
  def link_problem
    # routes are cleaned up. Will remove this in the next PR
    Rails.logger.info 'bd_logs_for_no_coverage link_problem method called in ticket/tickets_controller.rb'
    head 400 and return unless !@item.is_service_request
    ticket_delegator = ::Ticket::TicketDelegator.new(@item, {associate_problem_id: params[:problem_id]})
    render_errors(ticket_delegator.errors, ticket_delegator.error_options) and return unless ticket_delegator.valid?
    @item.link_problem ticket_delegator.associate_problem_id
    head 200
  end
  # :nocov:

  # :nocov:
  # This method was not used anymore after this PR change https://github.com/freshdesk/itildesk/pull/16937/files.
  def unlink_problem
    Rails.logger.info 'bd_logs_for_no_coverage unlink_problem method called in ticket/tickets_controller.rb'
    # routes are cleaned up. Will remove this in the next PR
    @item.unlink_problem
    head 200
  end
  # :nocov:

  def list_changes
    # params[:type] = list_change || change_causes
    # changes_attribute_for_getter, change_causes_attribute_for_getter
    # multi_association erm flag revisit
    other_change_display_id = @ticket.safe_send("#{get_opposite_type(params[:type]).to_s.pluralize}_attribute_for_getter", attribute_type: :display_id)
    item = permissible_changes.visible.changes_for_incident(other_change_display_id, current_account.id).includes(:itil_module_status).all
    render_view(blue_print, item, 200, { view: :associated_change, root: :changes})
  end

  def associated_change
    # Send ?change_cause=true in url to extract change_cause
    # sample http://jerry.freshservice-dev.com:4000/api/_/tickets/9/list_associated_changes?change_cause=true
    item = params["change_cause"] ? @item.list_change_causes : @item.list_changes
    item.nil? ? (head 204) : render_view(blue_print, item, 200, { view: :associated_change, root: :change})
  end

  # :nocov:
  # This method was not used anymore after this PR change https://github.com/freshdesk/itildesk/pull/16937/files.
  def link_change
    Rails.logger.info 'bd_logs_for_no_coverage link_change method called in ticket/tickets_controller.rb'
    # routes are cleaned up. Will remove this in the next PR
    ticket_delegator = ::Ticket::TicketDelegator.new(@item, {associate_change_id: params[:change_id]})
    render_errors(ticket_delegator.errors, ticket_delegator.error_options) and return unless ticket_delegator.valid?
    @item.link_change ticket_delegator.associate_change_id, params[:type].singularize
    head 200
  end
  # :nocov:

  # :nocov:
  # This method was not used anymore after this PR change https://github.com/freshdesk/itildesk/pull/16937/files.
  def unlink_change
    Rails.logger.info 'bd_logs_for_no_coverage unlink_change method called in ticket/tickets_controller.rb'
    # routes are cleaned up. Will remove this in the next PR
    @item.unlink_change params[:type].singularize
    head 200
  end
  # :nocov:

  def recent_tickets
    items = current_account.tickets.permissible(current_user).requester_active(@item.requester).visible.includes(:ticket_states, :ticket_status, :group, :responder, :requester, :ticket_body).where("id != ?", @item.id).newest(5)
    render_view(blue_print, items, 200, { view: :recent_tickets})
  end

  def associated_assets
    req_item = @item.requested_catalog_items.exclude_archived_ws({ join_table: :item, association_name: 'catalog_items' }).first if @item && @item.loaner_service_request?
    get_associated_assets(req_item)
  end

  def associate_assets
    asset_params = {"cmdb_requests_attributes" => {"item_ids" => @ticket_filter.item_ids} }
    if @item.loaner_service_request?
      req_item = @item.get_requested_loaner_item
      req_item.update(asset_params)
    else
      @item.update(asset_params)
    end
    get_associated_assets(req_item)
  end

  def associate_impacted_services
    asset_params = {"cmdb_requests_attributes" => {"item_ids" => @ticket_filter.item_ids, "cmdb_request_type" => "service" }}
    @item.update!(asset_params)
    impacted_services
  end

  def detach_asset
    access_denied and return if current_user.business_agent?
    @cmdb_req.destroy
    head 204
  end

  def replace_asset
    req_item = @item.requested_catalog_items.first
    req_item.replace_ci(@ticket_filter.item_ids)
    Account.current.itam_powered_from_device42? ? (render '/response', status: :ok) : get_associated_assets(req_item)
  end

  def field_suggestion
    access_denied and return unless Account.current.tfs_enabled? && (current_account.freddy_copilot_addon? || current_account.freddy_migration_enterprise_addon?)
    suggestions = Account.current.tfs_predict? ? Freddy::Tfs::TicketFieldSuggestions.new(ticket: @item).call : @item.ml_tfs_attributes.with_indifferent_access
    suggestions[:fields] = validate_suggested_category_fields(suggestions[:fields]) if suggestions[:fields].present? && (suggestions[:fields].keys & TicketConstants::CATEGORY_FIELDS.map(&:to_s)).present?
    @response_data = suggestions
    send_tfs_suggestion_logs if suggestions[:fields].present? && suggestions[:show_predicted]
    render '/response', status: :ok
  end

  def filter
    page = params[:page] ? params[:page].to_i : ApiSearchConstants::DEFAULT_PAGE
    per_page = params[:per_page] ? params[:per_page].to_i : ApiSearchConstants::MAX_ITEMS_PER_PAGE
    @parsed_params << " AND #{workspace_permission('ticket')}"

    params_hash = { freshquery: @parsed_params,
                    request_id: UUIDTools::UUID.timestamp_create.hexdigest,
                    search_term: "this",
                    offset: per_page * (page.to_i - 1),
                    size: per_page,
                    from: per_page * (page.to_i - 1),
                    sort_by: "created_at",
                    sort_direction: "desc"
                  }
    begin
      query_handler = Search::V2::QueryHandler.new({
          account_id:   current_account.id,
          context:      :search_ticket_api,
          es_models:    ApiSearchConstants::TICKET_FILTER_ASSOCIATIONS_WITH_NON_FILTERABLE_DATA,
          current_page: page,
          per_page:     per_page,
          types:        ['ticket'],
          es_params:    params_hash
      })
      @items = query_handler.query_results
      total_entries = query_handler.total_entries
      Current.ff_columns = Account.current.flexifields_names_from_cache.values
      response_hash = ::Ticket::TicketBlueprint.render_as_hash(@items, { view: :ticket_filter_view, root: :tickets, mapping: get_name_mapping })
      response_hash['total'] = total_entries
      @json_response = response_hash.to_json
      render '/json_response'
    rescue Exception => e
      if e.is_a? SearchService::Errors::RequestTimedOutException
        Rails.logger.info("Es read request timed out for account id #{Account.current.id} and user_id #{User.current.id}")
      end
      NewRelic::Agent.notice_error(e)
    end
  end

  def export
    params[cname][:start_date] = params[:start_date]
    params[cname][:end_date] = params[:end_date]
    SidekiqWorker.enqueue(Export::TicketsExport, params[cname])
    @response_data = { success: true }
    render "/response", status: 202
  end

  def latest_note
    latest_note = @item.notes.visible.exclude_source('meta').newest_first.first
    if latest_note
      render_view(::Ticket::NoteBlueprint, latest_note, :ok, { view: :table_ui_note_hover_card, ticket_id: @item.display_id, root: :conversation })
      return
    end
    @response_data = { ticket: { id: @item.display_id, description_text: Nokogiri::HTML(@item.description).text } }
    render "/response"
  end

  def csat_response
    survey_result = @item.survey_results.recently_rated.first
    if survey_result.present?
      view_name = private_api? ? :response_data : :public_api_survey_v4
      render_view(SurveyResultBlueprint, survey_result, 200, { view: view_name, root: :csat_response })
    else
      head 204
    end
  end

  def spam
    @item.get_exclude_child_incidents = request.params["isExcludeChildIncidents"]
    mark_as_spam(@item, true)
    head :no_content
  end

  def unspam
    mark_as_spam(@item, false)
    head :no_content
  end

  def close
    bulk_failed_items_hash = BulkTicketFailureResponse.get_failed_items_hash(action, { unprivileged_ids: @unprivileged_ids })
    status_id = ::Ticket::TicketField::TicketStatus::CLOSED
    bulk_failed_items_hash = process_item_closure(@item, status_id, bulk_failed_items_hash)
    @response_data = BulkTicketFailureResponse.get_bulk_error_response(bulk_failed_items_hash)
    head :no_content and return if @response_data[:errors].empty?
    render '/response', status: :unprocessable_entity
  end

  def spam_multiple
    @response_data = {}
    requesters = @items.map { |item| item.requester.id if item.requester.is_real_customer? }.compact
    @response_data[:meta] = { requester_ids: requesters }

      ticket_ids = @items.map(&:display_id)
      SidekiqWorker.enqueue(Ticket::MarkAsSpamWorker, ticket_display_ids: ticket_ids, spam: true)
      @response_data[:success] = { ids: ticket_ids }

    return render '/response', status: :ok if @unprivileged_ids.empty?

    failed_items_info = BulkTicketFailureResponse.get_failed_items_hash(action, unprivileged_ids: @unprivileged_ids)
    @response_data.merge!(BulkTicketFailureResponse.get_bulk_error_response(failed_items_info))
    render '/response', status: :multi_status
  end

  def unspam_multiple
      SidekiqWorker.enqueue(Ticket::MarkAsSpamWorker, ticket_display_ids: @items.map(&:display_id), spam: false)

    return head :no_content if @unprivileged_ids.empty?

    failed_items_info = BulkTicketFailureResponse.get_failed_items_hash(action, unprivileged_ids: @unprivileged_ids)
    @response_data = BulkTicketFailureResponse.get_bulk_error_response(failed_items_info)
    render '/response', status: :multi_status
  end

  def delete_multiple
      SidekiqWorker.enqueue(Ticket::MarkAsDeletedWorker, ticket_display_ids: @items.map(&:display_id), deleted: true, action: action, disable_notification: notification_not_required?)
    render_bulk_action_response
  end

  def restore_multiple
      SidekiqWorker.enqueue(Ticket::MarkAsDeletedWorker, ticket_display_ids: @items.map(&:display_id), deleted: false, action: action)
    render_bulk_action_response
  end

  def close_multiple
    # Currently close doesn't consider child tickets with an id less than the parents id. Should this be considered?
    bulk_failed_items_hash = BulkTicketFailureResponse.get_failed_items_hash(action, { unprivileged_ids: @unprivileged_ids })
    status_id = ::Ticket::TicketField::TicketStatus::CLOSED
    @items.each do |item|
      next if item.status.eql?(status_id)
      bulk_failed_items_hash = process_item_closure(item, status_id, bulk_failed_items_hash)
    end

    @ticket_ids.present? && SidekiqWorker.enqueue(Ticket::MarkAsClosedWorker, ticket_ids: @ticket_ids, status_id: status_id, action: action, disable_notification: notification_not_required?)

    @response_data = BulkTicketFailureResponse.get_bulk_error_response(bulk_failed_items_hash)
    head :no_content and return if @response_data[:errors].empty?
    render '/response', status: :multi_status
  end

  def assign_multiple
    bulk_failed_items_info, group_id, responder_id, br_validate_fields, agent_groups = prepare_tickets_assignment_data
      ticket_ids = @items.map(&:display_id) - @failed_ids
      SidekiqWorker.enqueue(
        Ticket::AssignMultipleWorker,
        ticket_display_ids: ticket_ids,
        group_id: group_id,
        responder_id: responder_id,
        agent_groups: agent_groups
      ) if ticket_ids.present?
    @response_data = BulkTicketFailureResponse.get_bulk_error_response(bulk_failed_items_info)
    log_copilot_metrics(event_type: COPILOT::STS_ACTIONS[:ASSIGN_TICKET], context_type: COPILOT::CONTEXT_TYPES[:SIMILAR_INCIDENT_SUGGESTER], ticket_ids: Array(@items).map(&:display_id).join(','))
    send_copilot_analytics(action: COPILOT::STS_ACTIONS[:ASSIGN_TICKET], ticket: @items.first)
    head :no_content and return if @response_data[:errors].empty?
    render '/response', status: :multi_status
  end
  alias_method :pick_up, :assign_multiple

  def intelligent_assign_multiple
    Ticket::IntelligentAssignMultiple.call(@items.map(&:display_id)) if @items.present?
    @response_data = BulkTicketFailureResponse.get_bulk_error_response(BulkTicketFailureResponse.get_failed_items_hash(action, { unprivileged_ids: @unprivileged_ids }))
    head :no_content and return if @response_data[:errors].empty?
    render_data(@response_data, status: :multi_status)
  end

  def load_miniature_ticket_details
    @response_data = {}

    order_by = params[:order_by] || 'desc'
    limit = (params[:limit].nil? || params[:limit].to_i > 3) ? 3 : params[:limit].to_i
    @response_data = blue_print.render_as_hash(@item, view: :similar_incidents, select_fields: [:requester, :created_at, :source, :description, :status, :assigned_to, :attachment, :cloud_files, :conversations, :user], limit: limit, order_by: order_by, root: :ticket)
    total_conversations = @item.conversation_without_meta_count
    limit = (limit > total_conversations) ? total_conversations : limit
    @response_data[:ticket][:meta] = { conversations_count: total_conversations, sorted_order: order_by, loaded_conversations: limit} if total_conversations > 0
    render "/response"
  end

  def mappings
    predecessor_ticket = @item.predecessor_ticket || @item.predecessor_archived_ticket
    successor_tickets = params['successor_type'].eql?('archived') ? @item.successor_archived_tickets : @item.successor_tickets
    @response_data = { predecessor_ticket: eob_association_data([predecessor_ticket]).first, successor_tickets: eob_association_data(successor_tickets) }
    render "/response"
  end

  def execute_scenario
    @response_data = ::Ticket::ExecuteScenario.call(@scenario_rule, @items)
    return render_errors(@response_data[:item_errors]) if @response_data&.key?(:item_errors)
    return render('/response', status: @response_data.delete(:status)) if @response_data.present?
    head 204
  end

  def split_ticket
    @source_ticket = @item
    @note = @source_ticket.notes.find(params[:note_id])
    render_errors({ message: 'cannot_split_the_note' }) and return unless @note.can_split?
    result = create_ticket_from_note
    render_errors(@item.errors) and return unless result[:success]
    update_split_activity
    render_view(blue_print, @item, 201, {view: :public_api, root: :ticket}, true)
  end

  def adjacent_tickets
    @response_data = { previous_ticket: @previous_ticket, next_ticket: @next_ticket }
    render "/response"
  end

  # GET .../tickets/:id/score — returns the ticket's current XLA live score.
  #
  # Delegates to `Policy::Xla::LiveScoreService` in the base app, which is
  # entity-agnostic and reused by any entity that includes
  # `PolicyConcerns::Xla` (currently Ticket; Change/Problem to follow). The
  # service owns the fresh-vs-stale decision (policy + entity state), the
  # detailed-view gating, and error handling.
  #
  # Pass ?detailed_view=true to include `detailed_parameters` +
  # `protips_sub_attributes`. The service will silently drop the detailed
  # slice when the bound policy is inactive or deleted.
  def score
    params[:detailed_view] = ActiveModel::Type::Boolean.new.cast(params[:detailed_view])
    render_view(
      ::Policy::Xla::LiveScoreBlueprint,
      ::Policy::Xla::LiveScoreService.new(@item, detailed_view: params[:detailed_view]).call,
      :ok,
      { view: :live_score_metrics, detailed_view: params[:detailed_view] }
    )
  end

  # :nocov:
  # It seems this drop_notifications moved to Itil::TicketsController
  def drop_notifications
    Rails.logger.info 'bd_logs_for_no_coverage drop_notifications method called in ticket/tickets_controller.rb'
    unless snooze_alert_redis_value == 0
      ttl = (24.hour - (Time.now - @item.created_at)).to_i
      if ttl > 0
        $redis_alerts.set(snooze_alert_redis_key, @item.id)
        $redis_alerts.expire(snooze_alert_redis_key, ttl)
      end
      summary_response({ success: true })
    else
      summary_response({ success: false, message: 'Alert notification is already snoozed'.freeze })
    end
  end
  # :nocov:

  # :nocov:
  # It seems this record_notifications moved to Itil::TicketsController
  def record_notifications
    Rails.logger.info 'bd_logs_for_no_coverage record_notifications method called in ticket/tickets_controller.rb'
    if $redis_alerts.del(snooze_alert_redis_key) == 1
      summary_response({ success: true })
    else
      summary_response({ success: false, message: 'Alert notification is already recorded'.freeze })
    end
  end
  # :nocov:

  def move_workspace
    errors = {errors: []}
    priv_failed_tickets = []
    br_failed_tickets = []

    @items.each do |item|
      is_valid_ticket = User.current.privilege?(:move_tickets, item)
      if is_valid_ticket
        validate_business_rules(:agent, :edit_form, params[cname], nil, item, false, nil, {api_layer: private_api?, render: false, current_action: action_name.to_sym})
        if item.errors[:business_rules].present?
          Rails.logger.info("Business rules failed for entity: #{item.errors[:business_rules]}")
          br_failed_tickets << item.display_id
          is_valid_ticket = false
        end
      else
        priv_failed_tickets << item.display_id
      end
      @ticket_ids << item.display_id if is_valid_ticket
    end

    move_ws_priv_error_hash = { errors: [message: ErrorConstants::ERROR_MESSAGES[:move_access_denied], ids: priv_failed_tickets, failed_count: priv_failed_tickets.length, code: 'move_access_denied'], status: :bad_request } if priv_failed_tickets.present?
    move_ws_br_error_hash = { errors: [message: ErrorConstants::ERROR_MESSAGES[:move_business_rules_violated], ids: br_failed_tickets, failed_count: br_failed_tickets.length, code: 'move_business_rules_violated'], status: :bad_request } if br_failed_tickets.present?
    errors[:errors] << move_ws_priv_error_hash[:errors] if move_ws_priv_error_hash.present?
    errors[:errors] << move_ws_br_error_hash[:errors] if move_ws_br_error_hash.present?

    if errors[:errors].present?
      errors[:errors].flatten!
      @response_data = errors
      render '/response', status: :multi_status
    else
      head :no_content
    end
  end

  def move_ws
    if @item.update(params[cname])
      render_view(blue_print, @item.reload, 200, { view: :table_ui_private, root: :ticket })
    else
      render_custom_errors(@item)
    end
  end

  def skip_business_rule?
    (Account.current.ticket_summary_enabled? && private_api? && params.key?(:summary))
  end

  def acknowledge
    @item.acknowledged_by = api_current_user
    if @item.save
      @response_data = {
        ticket: {
          id: @item.display_id,
          acknowledged_by_id: @item.acknowledged_by_id,
          acknowledged_at: @item.acknowledged_at,
          responder_id: @item.responder_id
        }
      }
      render '/response'
    else
      render_errors(@item.errors)
    end
  end

  def promote_demote_render_options
    render_opts = { view: public_api? ? :public_api_create_and_update : :private_api }
    if public_api?
      render_opts[:root] = :ticket
      render_opts.merge!(blueprinter_options)
    end
    render_opts
  end

  def promote_demote_blueprint
    public_api? ? blue_print : ::Ticket::PromoteDemoteBlueprint
  end

  # Not changing to generic method like promote as there are many validation checks based on this action name.
  # Need to clean this up later
  def promote_to_mi
    @item.ticket_type = public_api? ? params[cname][:type] : TicketConstants::MAJOR_INCIDENT
    if @item.save
      render_view(promote_demote_blueprint, @item, :ok, promote_demote_render_options)
    else
      render_errors(@item.errors)
    end
  end

  def demote_mi
    @item.ticket_type = public_api? ? params[cname][:type] : TicketConstants::INCIDENT
    if @item.save
      render_view(promote_demote_blueprint, @item, :ok, promote_demote_render_options)
    else
      render_errors(@item.errors)
    end
  end

  private

  def allowed_to_access?
    freddy_endpoint_privileges = Ticket::FreddyTicketConstants::FREDDY_ENDPOINT_PRIVILEGES[action]
    return check_freddy_privileges?(freddy_endpoint_privileges) if freddy_endpoint_privileges.present?
    return true if super
    # Adding this to allow sharer tiket access even without manage_tickets pivilege for readonly view
    if shared_ticket_allowed_api?
      load_object
      return shared_ticket?
    end
    # MIM: this method is overridden in major_incident_concern. For any future changes in this method, please do the impact check on the same.
    # now we are allowing ticket creation even if agent has no manage_ticket privilage but without manage_tickets we can't access ticket_form_fields
    # so added this check to allow the access in the case if agent don't have manage_tickets privilage
    ember_or_native_mobile? && current_action?('api_form_fields') && api_current_user.privilege?(:helpdesk_actions)
  end

  def virtual_agent_extra_params
    {
      "freddy_message_id" => params[:freddy_message_id],
      "submitted_response" => params[:summary]
    }
  end

  def send_copilot_analytics(action:, ticket:, context_type: 'similar_incident_suggester')
    return unless current_user.copilot_abilities_role?
    Freddy::CopilotReportsGenerate.new(params: {
      action: action,
      context_type: context_type,
      ticket_id: ticket.display_id,
      user_id: current_user.id
    }).call
  end

  def validate_workspace_for_child_ticket
    render_errors({ child_ticket: :child_ticket_inactive_client }) if @parent_ticket.workspace.inactive?
    render_errors({ errors: CustomTranslate.by_strategy('helpdesk.tickets.invalid_child_ticket_ws') }) unless @parent_ticket.workspace_id.eql?(params[cname][:workspace_id])
  end

  def validate_workspace_for_parent_ticket
    render_errors({ parent_ticket: :parent_ticket_inactive_client }) if @child_source_ticket.workspace.inactive?
    render_errors({ errors: CustomTranslate.by_strategy('helpdesk.tickets.invalid_parent_ticket_ws') }) unless @child_source_ticket.workspace_id.eql?(params[cname][:workspace_id])
  end

  def create_child_ticket?
    params[:actual_action].eql?(::Ticket::ApiTicketConstants::CREATE_CHILD_TICKET_ACTION)
  end

  def create_parent_ticket?
    current_account.itsm_parent_association? && params[:actual_action].eql?(::Ticket::ApiTicketConstants::CREATE_PARENT_TICKET_ACTION)
  end

  def nscname
    'ticket'
  end

  def set_time_zone
    super and return unless create? || update? || show?
    Time.zone = TimeZone.set_time_zone and return if (show? && private_api?) || (update? && ember_source?)
    Time.zone = ApiConstants::UTC
  end

  def collect_fields_to_push_to_ml
    return unless @item.show_ml_tfs?
    @item.show_ml_tfs = false
    @fields_hash = Config.ml_tfs_config[:fields].each_with_object({}) do |key, obj|
      obj[key] = params[key] || ((Account.current.mee_tfs_custom_fields? && params[:custom_fields]) ? params[:custom_fields][key] : nil)
    end
    @fields_hash[:predicted] = @item.ml_tfs_attributes[:fields]
    @fields_hash[:id] = @item.id
  end

  def push_to_ml
    SidekiqWorker.enqueue(Ml::TicketFieldSuggester::Feedback, @fields_hash) if @fields_hash
  end

  # :nocov:
  # this method used only for drop_notication & record_notifications API. But those API's moved to Itil::TicketsController.
  def verify_alert?
    Rails.logger.info 'bd_logs_for_no_coverage verify_alert? method called in ticket/tickets_controller.rb'
    return if valid_alert?
    summary_response({ success: false, message: 'Invalid operation'.freeze }) and return
  end
  # :nocov:

  def valid_alert?
    @item.alert? && @item.created_at > 24.hours.ago && !@item.resolved? && !@item.closed?
  end

  # :nocov:
  # this method is used in drop_notication & record_notifications API. But those API's moved to Itil::TicketsController.
  def summary_response(resp_hash)
    Rails.logger.info 'bd_logs_for_no_coverage summary_response method called in ticket/tickets_controller.rb'
    @json_response = resp_hash.to_json
    render '/json_response'
  end
  # :nocov:

  def mark_as_spam(item, spam = true)
    # reverse unspams the tickets
    return true if item.spam == spam
    item.spam = spam
    return item.save
  end

  def render_show
    sideload_associations if @include_validation.include_array.present?
    render_response(@render_options)
  end

  def load_adjacent_tickets
    access_denied and return if @item.deleted || @item.spam
    @previous_ticket = find_adjacent_item(:prev)
    @next_ticket = find_adjacent_item(:next)
  end

  def verify_adjacent_ticket_id
    @previous_ticket = update_ticket_id(@previous_ticket)
    @next_ticket = update_ticket_id(@next_ticket)
  end

  def update_ticket_id(ticket_id)
    (ticket_id.present? && ticket_id.to_s != '-1') ? ticket_id.to_i : nil
  end

  def set_quick_action_success_response
    load_personalised_columns
    @selected_columns = @personalised_columns_view ? @personalised_columns_view.data_set["columns"].symbolize_keys! : {}
    ActiveRecord::Associations::Preloader.new(records: Array(@item), associations: { flexifield: {flexifield_def: {flexifield_def_entries: :ticket_field}}}).call
    ::Ticket::TicketBlueprint.render_as_hash(@item, { view: :table_ui_private, root: :ticket, include: params[:include], selected_columns: @selected_columns.keys.map(&:to_s) })
  end

    def cmdb_available?
      access_denied unless current_account.ham_enabled?
    end

    def valid_service_request_type?
      if %i(associate_impacted_services associate_assets).include?(action)
        access_denied if @item.loaner_service_request? && @item.cmdb_requests.first
      else
        # only replace_asset comes here for now
        access_denied unless @item.loaner_service_request?
      end
    end

    def delegator
      ::Ticket::TicketDelegator
    end

    # Same as http://apidock.com/rails/Hash/extract! without the shortcomings in http://apidock.com/rails/Hash/extract%21#1530-Non-existent-key-semantics-changed-
    # extract the keys from the hash & delete the same in the original hash to avoid repeat assignments
    def validatable_delegator_attributes
      ticket_delegator_attributes = ::Ticket::ApiTicketConstants::VALIDATABLE_DELEGATOR_ATTRIBUTES
      ticket_delegator_attributes |= PlanningConcern::WLM_FIELDS if Account.current.workload_management_enabled?
      params[cname].select do |key, value|
        (params[cname].delete(key); true) if ticket_delegator_attributes.include?(key)
      end
    end

    def get_opposite_type(type)
      (type == "changes".freeze) ? :change_cause : :change
    end

    def bulk_actions_validation
      if [:delete_forever, :delete_multiple, :move_workspace].include?(action_name.to_sym)
        params.require(:ids)
        bulk_ticket_actions_validation = ::Ticket::BulkTicketActionsValidation.new(params)
      else
        params[cname].permit(:ids, *get_bulk_validation_fields)
        bulk_ticket_actions_validation = ::Ticket::BulkTicketActionsValidation.new(params[cname])
      end
      render_errors(bulk_ticket_actions_validation.errors, bulk_ticket_actions_validation.error_options) unless bulk_ticket_actions_validation.valid?(action)
    end

    def get_bulk_validation_fields
      if current_action?('close_multiple')
        [:disable_notification]
      elsif current_action?('execute_scenario')
        [:scenario_id]
      elsif current_action?('assign_multiple')
        [:group_id, :responder_id]
      else
        []
      end
    end

    def validate_scenario_and_tickets
      @scenario_rule = current_account.scn_automations.find_by(id: params[cname][:scenario_id])
      scenario_delegator_errors, scenario_delegator_error_options = ::Ticket::TicketDelegator.validate_scenario_id(@scenario_rule, params[cname][:scenario_id])
      if @unprivileged_ids.present?
        scenario_delegator_errors = {} if scenario_delegator_errors.nil?
        scenario_delegator_error_options = {} if scenario_delegator_error_options.nil?
        scenario_delegator_errors[:invalid_ticket_ids] = :invalid_list
        scenario_delegator_error_options[:invalid_ticket_ids] = { list: "#{@unprivileged_ids.join(', ')}" }
      end
      render_errors(scenario_delegator_errors, scenario_delegator_error_options) if scenario_delegator_errors
    end

    def assign_multiple_sanitization
      bulk_assign_delegator = ::Ticket::TicketQuickUpdateDelegator.new(HashWithIndifferentAccess.new(
        {assign: 'bulk_assign_agent', value: params[cname][:group_id], sub_value: params[cname][:responder_id]}), cname)
      render_custom_errors(bulk_assign_delegator, true) unless bulk_assign_delegator.valid?
    end

    def sideload_associations
      @include_validation.include_array.each { |association| increment_api_credit_by(1) }
    end

    def prepare_tickets_assignment_data
      bulk_failed_items_info = BulkTicketFailureResponse.get_failed_items_hash(action, { unprivileged_ids: @unprivileged_ids })
      group_id = params[cname][:group_id]
      responder_id = current_action?('pick_up') ? current_user.id : params[cname][:responder_id]

      br_validate_fields = { responder_id: responder_id }
      if group_id
        br_validate_fields[:group_id] = group_id
      else
        agent_groups = current_account.agent_groups.participant.where(user_id: responder_id).pluck(:group_id)
      end

      @items.each do |item|
        validate_business_rules(:agent, :edit_form, br_validate_fields, nil, item, false, nil, {render: false})
        bulk_failed_items_info[:violated_business_rules][:ids] << item.display_id and next if item.errors[:business_rules].present?
        bulk_failed_items_info[:violated_business_agent_ws][:ids] << item.display_id if invalid_responder?(item, responder_id)
        bulk_failed_items_info[:violated_agent_groups_items][:ids] << item.display_id if !group_id && item.group_id.present? && !agent_groups.include?(item.group_id)
        bulk_failed_items_info[:workspace_configurations_violated][:ids] << item.display_id if workspace_privileges_violated?(item, responder_id)
      end

      @failed_ids = bulk_failed_items_info.values.map { |failure_hsh| failure_hsh[:ids] }.flatten.uniq

      [bulk_failed_items_info, group_id, responder_id, br_validate_fields, agent_groups]
    end

    def perform_tickets_assignment(group_id, responder_id, agent_groups)
      @items.each do |item|
        next if @failed_ids.present? && @failed_ids.include?(item.display_id)
        if group_id
          item.group_id = group_id
          item.responder_id = responder_id
        elsif item.group_id.nil? || agent_groups.include?(item.group_id)
          item.responder_id = responder_id
        end
        item.save
      end
    end

    def blueprinter_options
      preload_lookup_data if cname.eql?('ticket')
      options = { mapping: (@name_mapping || get_name_mapping), type_cast_num_to_str: private_ember_create_api? }
      options[:show_dex_fields] = params[:show_dex_fields].to_s.to_bool if params[:show_dex_fields].present?
      return options.merge!(sideload_options: @include_validation.include_array.to_a) if show?
      if update? || create? || current_action?('promote_to_mi') || current_action?('demote_mi')
        load_associations = get_load_associations
        options.merge!(sideload_options: load_associations.freeze) && @item.reload  if load_associations.present?
      end
      options
    end

    def get_load_associations
      [].tap do |associations|
        associations << 'problem' if @associate_problem_id
        associations << 'change'  if @change_initiated_by_ticket || @change_initiating_ticket
        associations << 'changes' if @change_initiated_by_ticket || @change_initiating_ticket || @changes_initiated_by_ticket || @changes_initiating_ticket
        associations << 'assets'  if @associate_ci
        associations << 'itam_entities' if @associate_itam_entities
        associations << 'impacted_services' if @associated_impacted_services
      end
    end

    def get_name_mapping
      # will be called only for index and show.
      # We want to avoid memcache call to get custom_field keys and hence following below approach.
      # Changing from flexi field to ticket fields so that multiselect can also be handled
      context = @item&.workspace || current_context
      ::Ticket::TicketsValidationHelper.name_mapping(context.ticket_fields_from_cache) if @item || @items.present?
    end

    def set_custom_errors(item = @item)
      @name_mapping = {} if @name_mapping.nil?
      ErrorHelper.rename_error_fields(::Ticket::ApiTicketConstants::FIELD_MAPPINGS.merge(@name_mapping), item)
    end

    # :nocov:
    # I don't see any usage of load_objects & conditional_preload_options method after introducing index API in this controller.
    # Rf: https://github.com/freshdesk/itildesk/commit/33980b103d1b2093e1b9edbeaf702f73cd53b7cd#diff-071886d3220533d4427798c3abbd92c8d96c80c387b35c0e69a5b24f66c4821c
    def load_objects
      Rails.logger.info 'bd_logs_for_no_coverage load_objects method called in ticket/tickets_controller.rb'
      super tickets_filter.preload(conditional_preload_options)
    end

    def conditional_preload_options
      preload_options = [:ticket_body, :schema_less_ticket, :flexifield]
      @ticket_filter.include_array.each do |assoc|
        preload_options << (::Ticket::ApiTicketConstants::INCLUDE_PRELOAD_MAPPING[assoc] || assoc)
        increment_api_credit_by(2)
      end
      preload_options
    end
    # :nocov:

    def validate_restore_item
      # Handled for service request child tickets
      if @item.minor_ticket? && @item.major_ticket.deleted?
        response_data = { errors: { parent_ticket: {
          human_display_id: @item.major_ticket.human_display_id,
          display_id: @item.major_ticket.display_id
        }}
        }
        render_data(response_data, status: :bad_request)
      elsif @item.major_incident?
        requires_feature(:major_incident)
      end
    end

    def validate_already_acknowledged
      render_request_error(:already_acknowledged_and_assigned, 400) if @item.acknowledged_by_id.present? && @item.responder_id.present?
    end

    def validate_archived_ticket
      log_and_render_404 if @item.nil? || !@item.is_a?(Helpdesk::Archived::Ticket)
    end

    def validate_route_iq_sync
      render_errors({suggestion_state: :sync_in_progress}, status: :bad_request) if IntelligentAssignment::Public::SyncStatusService.call(Account.current.id)
    end

    def order_clause
      order_by = params[:order_by] || ::Ticket::ApiTicketConstants::DEFAULT_ORDER_BY
      order_type = params[:order_type] || ::Ticket::ApiTicketConstants::DEFAULT_ORDER_TYPE
      { get_table_column(order_by) => order_type}
    end

    def tickets_filter
      filter = Helpdesk::Ticket.filter_conditions(@ticket_filter, api_current_user)
      filter_conditions = @ticket_filter.conditions.map!(&:to_sym)
      tickets = scoper.permissible(api_current_user)
      ticket_conditions = default_conditions(filter_conditions)
      filter_conditions.each do |key|
        clause = filter[key] || {}
        if clause[:conditions].is_a?(Hash)
          ticket_conditions.merge!(clause[:conditions])
        elsif clause[:conditions].is_a?(Array)
          tickets = tickets.where(clause[:conditions])
        end
        tickets = tickets.joins(clause[:joins])
        # method chaining is done here as, clause[:conditions] could be an array or a hash
      end
      ticket_conditions.merge!(add_workspace_context)
      tickets.where(ticket_conditions).order(order_clause)
    end

    def default_conditions(filter_conditions)
      # For spam filter, spam: true condition from model method #filter_conditions would override spam: false set here. And deleted: false would be set.
      # For deleted filter, spam is a don't care and deleted: true from model method #filter_conditions would override deleted: false set here.
      # For all others spam: false and deleted: false would be set.
      conditions = { deleted: false }
      conditions.merge!(spam: false) unless filter_conditions.include?(:deleted)
      conditions
    end

    def validate_filter_params
      # we can merge these 2 params to ::Ticket::ApiTicketConstants::INDEX_FIELDS once validation for query hash is merged to prestaging.
      params.permit(*::Ticket::ApiTicketConstants::INDEX_FIELDS, *ApiConstants::DEFAULT_INDEX_FIELDS, *additional_permitted_fields, *workspace_fields)
      @ticket_filter = ::Ticket::TicketFilterValidation.new(params, nil, string_request_params?)
      render_errors(@ticket_filter.errors, @ticket_filter.error_options) unless @ticket_filter.valid?
    end

  def additional_permitted_fields
    return [] unless ember_view?
    (::Ticket::ApiTicketConstants::TICKET_ADDITIONAL_PERMITTED_FIELDS)
  end

    def validate_search_params
      match = params[:query].match(/workspace_id:(\d+)/)
      ws_id = match[1] if match
      params_ws = if ws_id.present? && ws_id.to_i.in?([Workspace::WORKSPACE_DISPLAY_ID_ZERO, Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
        Workspace.global_workspace
      else
        Account.current.workspaces_from_cache_by_display_ids[ws_id.to_i]
      end
      RequestStore.store[:tickets_filter_workspace] = params_ws.presence || current_context
      params[:workspace_id] = RequestStore.store[:tickets_filter_workspace].display_id if Workspace.multi_workspace_mode?

      name_mapping_txt_fields = searchable_text_ff_fields
      custom_fields = name_mapping_txt_fields.empty? ? [nil] : name_mapping_txt_fields.keys
      params.permit(*::Ticket::ApiTicketConstants::SEARCH_ALLOWED_DEFAULT_FIELDS, *ApiConstants::DEFAULT_INDEX_FIELDS,
                    *custom_fields, *workspace_fields)
      @ticket_filter = ::Ticket::TicketFilterValidation.new(params.merge(cf: custom_fields))
      render_errors(@ticket_filter.errors, @ticket_filter.error_options) and return unless @ticket_filter.valid?
      @parsed_params = @ticket_filter.query
      # freshservice tickets with null values are indexed with 0 at search-service
      @parsed_params.gsub!('null', '0')
    end

    def validate_update_asset_params
      permitted_fields = Ticket::ApiTicketConstants::UPDATE_ASSET_FIELDS
      params[cname].permit(*permitted_fields)
      @ticket_filter = ::Ticket::TicketFilterValidation.new(params[cname].merge({ action: action }), @item)
      render_errors(@ticket_filter.errors, @ticket_filter.error_options) unless @ticket_filter.valid?
      @cmdb_req = @ticket_filter.cmdb_req if action.eql?(:detach_asset)
    end

    def validate_itam_powered_from_device42
      log_and_render_404 if Account.current.itam_powered_from_device42?
    end

    def validate_url_params
      params.permit(*::Ticket::ApiTicketConstants::SHOW_FIELDS, *ApiConstants::DEFAULT_PARAMS, *::Ticket::ApiTicketConstants::SHOW_DEX_FIELDS)
      allowed_include = private_api? ? ::Ticket::ApiTicketConstants::ALLOWED_PRIVATE_INCLUDE_PARAMS : ::Ticket::ApiTicketConstants::ALLOWED_INCLUDE_PARAMS
      @include_validation = ApiIncludeValidation.new(params, allowed_include)
      render_errors @include_validation.errors, @include_validation.error_options unless @include_validation.valid?
    end

    def sanitize_params
      build_ticket_status_attributes
      prepare_array_fields [:cc_emails, :attachments] # Tags not included as it requires more manipulation.

      # Assign cc_emails serialized hash & collect it in instance variables as it can't be built properly from params
      cc_emails = params[cname][:cc_emails].map { |email| extract_email(email) } if params[cname][:cc_emails]

      # Deleting the disable notification for disable_notfication?
      params[cname].delete('disable_notification') if disable_notification?

      # Delete response_suggested as it's only used for metrics tracking, not a ticket attribute. Capture before delete for send_resolution_notes_logs.
      @response_suggested = params[cname].delete('response_suggested')

      # Using .dup as otherwise its stored in reference format(&id0001 & *id001).
      @cc_emails = { cc_emails: cc_emails.dup, fwd_emails: [], reply_cc: cc_emails.dup, tkt_cc: cc_emails.dup } unless cc_emails.nil?
      # Set manual due by to override sla worker triggerd updates.
      params[cname][:manual_dueby] = true if params[cname][:due_by] || params[cname][:fr_due_by]

      if params[cname][:custom_fields] && !@ticket_validation_error_keys&.include?(:custom_fields)
        checkbox_names = ::Ticket::TicketsValidationHelper.custom_checkbox_names(@ticket_fields)
        ParamsHelper.assign_checkbox_value(params[cname][:custom_fields], checkbox_names, private_ember_create_or_update?)
      end

      params_to_be_deleted = [:cc_emails]
      [:due_by, :fr_due_by].each { |key| params_to_be_deleted << key if params[cname][key].nil? }
      ParamsHelper.clean_params(params_to_be_deleted, params[cname])

      # Assign original fields from api params and clean api params.
      ParamsHelper.assign_and_clean_params({ custom_fields: :custom_field, fr_due_by: :frDueBy,
                                             type: :ticket_type }, params[cname])

      ParamsHelper.unescape_html_keys_in_request_params_for(::Ticket::ApiTicketConstants::DEFAULT_CATEGORY_FIELDS, params[cname])

      if params[cname][:custom_field]
        @picklist_fields = current_context.all_ticket_custom_fields.each_with_object([]) { |field, arr| arr << field.name if ::Ticket::ApiTicketConstants::PICKLIST_FIELD_TYPES.include?(field.field_type) }
        ParamsHelper.unescape_html_keys_in_request_params_for(@picklist_fields, params[cname][:custom_field])
      end

      # Sanitizing is required to avoid duplicate records, we are sanitizing here instead of validating in model to avoid extra query.
      prepare_tags

      # build ticket body attributes from description and description_html
      build_ticket_body_attributes
      # build ticket attachment attributes
      build_attachment_attriutes

      # build resolution body attributes
      build_resolution_body_attributes

      remove_requested_for_params
      # During update set requester_id to nil if it is not a part of params and if any of the contact detail is given in the params
      if update? && !params[cname].key?(:requester_id) && (params[cname].keys & %w(email phone)).present?
        params[cname][:requester_id] = nil
      end
      #if both associate_ci and :assets keys present in request, take :assets prefarably and ignore :associate_ci
      if params[cname].key?(:assets)
        assets = params[cname].delete(:assets)
        @ci_param = { assets: assets }
        @associate_ci = ( assets || [] ).collect { |x| x[:display_id]&.to_i }.compact unless @ticket_validation_error_keys&.include?(:assets)
        params[cname].delete(:associate_ci)
      elsif params[cname].key?(:associate_ci)
        @ci_param = { associate_ci: params[cname].dig(:associate_ci) }
        @associate_ci = ParamsHelper.hash_like?(params[cname][:associate_ci]) ? params_hash(params[cname].delete(:associate_ci)) : params[cname].delete(:associate_ci)
      end

      @associate_itam_entities = { associate_itam_entities: params[cname].dig(:device42_cmdb_requests_attributes) } if params[cname].key?(:device42_cmdb_requests_attributes)

      if params[cname].key?(:impacted_services)
        impacted_services = params[cname].delete(:impacted_services)
        @associated_impacted_services = ( impacted_services || [] ).collect { |x| x[:display_id]&.to_i }.compact unless @ticket_validation_error_keys&.include?(:impacted_services)
      end

      # if both associate_problem_id and problem_display_id keys present in request, preference will be given to problem_display_id
      @associate_problem_id = ParamsHelper.hash_like?(params[cname][:problem]) ? params[cname].delete(:problem)[:display_id] : params[cname].delete(:associate_problem_id)
      @change_initiating_ticket = params[cname].delete(:change_initiating_ticket)[:display_id] if ParamsHelper.hash_like?(params[cname][:change_initiating_ticket])
      @change_initiated_by_ticket = params[cname].delete(:change_initiated_by_ticket)[:display_id] if ParamsHelper.hash_like?(params[cname][:change_initiated_by_ticket])
      @changes_initiating_ticket = params[cname].delete(:changes_initiating_ticket)[:display_id] if ParamsHelper.hash_like?(params[cname][:changes_initiating_ticket])
      @changes_initiated_by_ticket = params[cname].delete(:changes_initiated_by_ticket)[:display_id] if ParamsHelper.hash_like?(params[cname][:changes_initiated_by_ticket])
      [:problem, :associate_problem_id, :change_initiating_ticket, :changes_initiating_ticket , :changes_initiated_by_ticket ,  :change_initiated_by_ticket].each { |key| params[cname].delete(key) }
    end

    def build_attachment_attriutes
      @attachments = params[cname].delete(:attachments)
      @attachments.map! { |att| { resource: att } } if @attachments && !ember_or_native_mobile_create_or_update?
      @cloud_attachments = params[cname].delete(:cloud_attachments)
      @shared_attachments = params[cname].delete(:shared_attachments)
    end

    def itil_ticket_changes
      return unless @ticket_delegator.associate_problem_id || @ticket_delegator.changes_initiated_by_ticket || @ticket_delegator.changes_initiating_ticket
      Itil::MultiAssociationService.call(base_item: @item, associated_items: @ticket_delegator.changes_initiating_ticket, associated_item_type: Itil::ApiItilConstants::ITIL_ASSOCIATION_TYPES[:change_cause], action: :link) if @ticket_delegator.changes_initiating_ticket
      Itil::MultiAssociationService.call(base_item: @item, associated_items: @ticket_delegator.changes_initiated_by_ticket, associated_item_type: Itil::ApiItilConstants::ITIL_ASSOCIATION_TYPES[:change], action: :link) if @ticket_delegator.changes_initiated_by_ticket
      associate_problem if @ticket_delegator.associate_problem_id
    end

    def associate_problem
      problem = @item.list_problems
      if problem.present?
        return if @ticket_delegator.associate_problem_id == problem.id
        dissociate_existing_problem(problem)
      end
      Itil::MultiAssociationService.call(base_item: @item, associated_items: @ticket_delegator.associate_problem_id, associated_item_type: Itil::ApiItilConstants::ITIL_ASSOCIATION_TYPES[:problem], action: :link)
      send_copilot_analytics(action: COPILOT::STS_ACTIONS[:ASSOCIATE_PROBLEM], ticket: @item)
    end

    def dissociate_existing_problem(problem)
      Itil::MultiAssociationService.call(base_item: @item, associated_items: problem.id, associated_item_type: Itil::ApiItilConstants::ITIL_ASSOCIATION_TYPES[:problem], action: :unlink)
    end

    def prepare_tags
      params[cname][:tag_names] = params[cname].delete(:tags) if create? || params[cname].key?(:tags)
    end

    def validation_class
      (update? && (ember_source? || is_native_mobile?)) ? ::Ticket::TicketUpdateValidation : ::Ticket::TicketValidation
    end

    def action_required
      action_name
    end

    def validate_params
      set_default_values
      validate_privilege_bypass_mandatory_field
      return if performed?
      # Map flat CI ids to nested Device42 attributes if provided
      Itam::Services::Cmdb::ItilCiAttributesHelper.map_flat_entity_keys_to_itam_cmdb_requests!(params[cname]) if Account.current.itam_powered_from_device42?
      source_ids = Helpdesk::TicketSource.sources_key_by_name(current_account).keys
      params_hash = params[cname].merge(statuses: Helpdesk::TicketStatus.status_objects_from_cache(current_account), ticket_fields: @ticket_fields, source_ids: source_ids, bypass_mandatory: params[:bypass_mandatory], current_context: current_context)
      params_hash[:ember_create_api] = true if private_ember_create_api?
      params_hash[:ember_or_native_mobile_api] = true if ember_or_native_mobile_create?
      # Ember can not send the morethan 16 digits integer number to BE due to browser limitation so allowing to pass string data type instead of integer.
      params_hash[:allow_string_param_for_custom_number] = private_ember_create_or_update?
      params_hash[:reset_context] = @reset_context
      @ticket_validation = validation_class.new(params_hash, @item, string_request_params?)
      @is_valid = @ticket_validation.valid?(current_action?('properties') ? :update : action_name.to_sym)
      @ticket_validation_error_keys = @ticket_validation.errors.attribute_names & [:assets, :custom_fields, :impacted_services] unless @is_valid
    end

    def item_valid?
      defined?(@is_valid) ? @is_valid : super
    end

    def accessible_permit_keys
      field = "::Ticket::ApiTicketConstants::#{action_required.upcase}_FIELDS".constantize | ['custom_fields' => get_custom_fields]
      field |= [:attachments, :shared_attachments, cloud_attachments: [:attachment_url, :name, :provider]] if ember_or_native_mobile_create?
      field |= PlanningConcern::WLM_FIELDS if Account.current.workload_management_enabled?
      field |= ::Ticket::ApiTicketConstants::WORKSPACE_FIELD if action_required.in?(%w(create update))
      field |= ::Ticket::ApiTicketConstants::ADMIN_SUPPORTED_FIELDS if permit_admin_supported_fields?
      field |= ::Ticket::ApiTicketConstants::INCIDENT_UPDATE_FIELDS if permit_incident_update_fields?
      field |= ::Ticket::ApiTicketConstants::SR_REQUESTED_FOR_FIELDS if permit_sr_requested_for_fields?
      field |= fetch_associate_ci_fields
      field |= get_private_ember_update_api_fields if ember_or_native_mobile_update?
      field |= [::Ticket::ApiTicketConstants::CHANGES_INITIATING_TICKET_FIELD , ::Ticket::ApiTicketConstants::CHANGES_INITIATED_BY_TICKET_FIELD ].flatten
      field |= ::Ticket::ApiTicketConstants::RESOLUTION_NOTES_FIELD
      field |= ::Ticket::ApiTicketConstants::DEX_ASSET_FIELDS
      field |= ::Itam::Constants::ALLOWED_ITAM_QUERY_FIELD_NAMES if Account.current.itam_powered_from_device42?
      field
    end

    def permit_params
      reset_current_context if WorkspaceStrategies::Helpers::Ticket.fetch(:reset_workspace_context?, ws_context: current_context, workspace_id: params[cname][:workspace_id], item: @item)
      params['br_validation_excludes'] = params[cname].delete('br_validation_excludes')
      super
    end

    def get_custom_fields
      # We are obtaining the mapping in order to swap the field names while rendering(both successful and erroneous requests), instead of formatting the fields again.
      @ticket_fields = current_context.active_ticket_fields_from_cache.select { |x| !x.field_type.eql?('custom_content') }
      @name_mapping = ::Ticket::TicketsValidationHelper.name_mapping(@ticket_fields) # -> {:text_1 => :text}
      # Should not allow any key value pair inside custom fields hash if no custom fields are available for accnt.
      @name_mapping.empty? ? [nil] : @name_mapping.values
    end

    def get_table_column(column)
      params[:filter].eql?('archived') ? "ticket_archived_data.#{column}" : "helpdesk_tickets.#{column}"
    end

    def validate_privilege_bypass_mandatory_field
      render_errors(bypass_mandatory: 'Invalid field') if params.key?("bypass_mandatory") && (private_api? || !update? || is_native_mobile?)
      access_denied if update? && params.key?("bypass_mandatory") && !(current_user.is_account_admin? || current_user.is_admin?)
    end

    def private_ember_create_api?
      @private_ember_create_api ||= ember_source? and create?
    end

    def private_ember_update_api?
      @private_ember_update_api ||= ember_source? and update?
    end

    def ember_or_native_mobile_create?
      @ember_or_native_mobile_create ||= ember_or_native_mobile? && create?
    end

    def ember_or_native_mobile_update?
      @ember_or_native_mobile_update ||= ember_or_native_mobile? && update?
    end

    def ember_or_native_mobile_create_or_update?
        ember_or_native_mobile_create? || ember_or_native_mobile_update?
    end

    def private_ember_create_or_update?
      private_ember_create_api? || private_ember_update_api?
    end

    def search_service_error?
      @error_msg && ticket_filters_v2?
    end

    def update?
      @update ||= (current_action?('properties') || current_action?('update'))
    end

    def validate_properties_params
      permit_params
      validate_params
      sanitize_params
    end

    def handle_validation_errors
      unless @is_valid
        exclude_unmandated_fields
        render_custom_errors(@ticket_validation, true) and return if @ticket_validation.errors.any?
      end
      # TODO - Need to display consolidated business rule errors - Also evaluate if can be displayed along with field validation Errors.
      return unless @item.errors[:business_rules].any?
      render_errors(@item.errors) and return unless private_ember_create_or_update?
      @response_data = populate_private_api_br_errors(@item.errors[:business_rules])
      render '/response', status: @response_data.delete(:status)
    end

    # This method takes care of formatting error message for fields that might have escaped character in them like category, sub_category etc..
    # Params:
    # +array_of_field+:: An array containing keys for which corresponding message in error options has to be processed
    # +ticket_delegator+:: An object which has validation errors
    def format_error_options_in_ticket_delegator_for(array_of_field, ticket_delegator)
      ms_fields = Account.current.ticket_multi_select_fields_from_cache

      ticket_delegator.errors.each do |error|
        field = error.attribute
        # Since the field value is of symbol and array_of_field is in array of string format, below include check got failed even for valid case.
        # changing the field to string. added the RSpec cases as well.
        next unless array_of_field.include?(field.to_s) && error.options.is_a?(Hash) && error.options[:list].is_a?(String)
        if field.start_with?(Import::CustomField::PREFIX_KEY_FIELDS['custom_multi_select_dropdown'])
          ms_field = ms_fields[field.to_s]
          next if ms_field.blank?
          error.options[:list] = ms_field.ticket_picklist_value_from_cache.map { |x| CGI.unescape_html(x[:value]) }.join(',')
        else
          error.options[:list] = CGI.unescape_html(error.options[:list])
        end
      end
    end

    def format_error_options(ticket_delegator)
      fields_for_error_formatting = ::Ticket::ApiTicketConstants::DEFAULT_CATEGORY_FIELDS.map(&:to_s)
      fields_for_error_formatting |= @picklist_fields if defined?(@picklist_fields)
      format_error_options_in_ticket_delegator_for(fields_for_error_formatting, ticket_delegator)
    end

    def map_values_to_ids
      return if @ticket_validation_error_keys&.include?(:custom_fields)
      converted_value = ParamsHelper.convert_values_to_ids(@item, params[cname][:custom_field])
      @item.custom_field = converted_value if converted_value && create?
    end

    def set_default_values
      ParamsHelper.modify_custom_fields(params[cname][:custom_fields], @name_mapping.invert) # Using map instead of invert does not show any perf improvement.
    end

    def assign_protected
      @item.build_schema_less_ticket unless @item.schema_less_ticket
      @item.account = current_account
      @item.cc_email = @cc_emails unless @cc_emails.nil?
      build_normal_attachments(@item, @attachments) if @attachments && !ember_or_native_mobile_create_or_update?
      @custom_fields, @category_fields = params[cname][:custom_field], category_fields_hash
      if create? # assign attachments so that it will not be queried again in model callbacks
        @item.attachments = @item.attachments
        @item.ticket_body = @item.ticket_body # This will prevent ticket_body query during save
        @item.inline_attachments = @item.inline_attachments
      elsif update?
        check_and_nullify_nested_levels
        @item.assign_attributes(validatable_delegator_attributes)
      end
      assign_ticket_status
      assign_default_source if @item.source == 0
    end

    def ticket_permission?
      # Should allow to delete ticket based on agents ticket permission privileges.
      return if api_current_user.has_ticket_permission?(@item)
      render_request_error :access_denied, 403
    end

    def build_ticket_body_attributes
      return unless params[cname].key?(:description)
      ticket_body_hash = { ticket_body_attributes: { description_html: params[cname][:description] || "" } }
      params[cname].merge!(permit_hash(ticket_body_hash)).tap do |t|
        t.delete(:description)
      end
    end

    def build_resolution_body_attributes
      return unless params[cname].key?(:resolution_notes)
      resolution_body_hash = { resolution_notes_attributes: { notes_html: params[cname].delete(:resolution_notes) || '', user_id: api_current_user.id} }
      params[cname].merge!(permit_hash(resolution_body_hash))
    end

    def load_archive_supported_actions
      [:tabs, :adjacent_tickets, :associated_assets, :activities, :export_activities, :impacted_services, :show, :unarchive, :mappings, :csat_response, :ticket_freshdesk, :eval_sr_business_rule, :attachment_list]
    end

    def validate_move_ws_params
      api_validation = Itil::MoveWorkspaceValidation.new(params[cname])
      return if api_validation.valid?
      render_custom_errors(api_validation, true)
    end

    def sanitize_move_ws_params
      return if private_api?
      sanitize_ws_move_parameters(:manage_tickets, :responder_id, true)
    end

    def sanitize_move_ws_params_for_msp
      if Account.current.msp_client_acl?
        sanitize_ws_move_parameters(:manage_tickets, :responder_id, true)
      else
        api_delegator = Itil::MoveWorkspaceDelegator.new(params[cname])
        return if api_delegator.valid?
        render_custom_errors(api_delegator, true)
      end
    end

    def validate_move_ws_ticket
      render_errors({ workspace_id: I18n.t('api_error_messages.move.invalid_source_client') }) unless @item.workspace.default_workspace?
    end

    def validate_move_ws_tickets
      render_errors({ workspace_id: I18n.t('api_error_messages.move.invalid_source_client') }) unless @items.all? { |item| item.workspace.default_workspace? }
    end

    def load_tickets_from_ids
      ids = params[:ids].is_a?(Array) ? params[:ids] : params[:ids].split(',').map(&:to_i)
      params[cname].delete('ids')
      @items = scoper.includes(:workspace).where(display_id: ids)
    end

    def assign_ticket_status
      @item[:status] = params[cname].delete(:status) if params[cname].key?(:status)# We are removing status from params as status= model method makes memcache calls.
      @item[:status] ||= OPEN
    end

    def assign_default_source
      @item.source = TicketConstants::SOURCE_KEYS_BY_TOKEN[:phone]
    end

    def assign_requested_for
      return unless @item.service_request? || ((action_required.eql?('update') || ember_or_native_mobile_create?) && TicketConstants.request_ticket_type?(params[cname]['ticket_type'] || @item.ticket_type))
      @requested_for = current_account.all_users.find_by(id: @requested_for_id) if @requested_for_id
      @requested_for ||= User.get_user_with_email(@requested_for_email, false, @item.workspace_id) if @requested_for_email
      return unless @requested_for
      @item.service_requested_for = @requested_for
    end

    def remove_requested_for_params
      @requested_for_id = params[cname].delete(:requested_for_id)
      @requested_for_email = params[cname].delete(:requested_for_email)
    end

    def add_cloud_attachments
      return unless @cloud_attachments
      build_cloud_files_attachments(@item, @cloud_attachments)
    end

    def error_options_mappings
      @name_mapping.merge(::Ticket::ApiTicketConstants::FIELD_MAPPINGS)
    end

    def valid_content_type?
      return true if super
      allowed_content_types = ::Ticket::ApiTicketConstants::ALLOWED_CONTENT_TYPE_FOR_ACTION[action_name.to_sym] || [:json]
      allowed_content_types.include?(request.content_mime_type.ref)
    end

    def ci_assoc_via_api
      return unless @associate_ci.present? && current_account.ham_enabled?
      return if @associate_ci.is_a?(Array)
      val_arr = @associate_ci.map { |k, v| "#{k} => #{v}" }
      attached_asset = associate_ci(@item, val_arr)
      render_request_error :inaccessible_or_invalid_asset, 403 if attached_asset.nil?
    end

    def save_personalized_onboarding_progress
      if action_name.to_sym == :quick_action
        return unless params[:assign] && params[:assign] == 'status' && (params[:value] == RESOLVED || params[:value] == CLOSED) && can_save_progress?
      else
        return unless can_save_progress?
      end
      save_onboarding_progress
    end

    def category_fields_hash
      ::Ticket::ApiTicketConstants::DEFAULT_CATEGORY_FIELDS.each_with_object({}) { |k, h| h[k] = params[cname][k] if params[cname][k] }
    end

    def sanitize_view_pref_params
      @view_preference = params.delete(:view_preference)&.to_sym
      render_request_error(:bad_request, 400) unless TicketConstants::VIEW_PREFERENCES_EMBER.include? @view_preference
    end

    def ticket_filter
      current_filter
    end

    def validate_action_feature?
      ::Ticket::ApiTicketConstants::VALIDATE_ACTIONS.include?(params[:action])
    end

    def requires_feature_for_create
      if current_account.itsm_parent_association?
        (create_child_ticket? || create_parent_ticket?) && requires_feature(:related_tickets)
      else
        create_child_ticket? && requires_feature(:related_tickets)
      end
    end

    def associate_parent
      association = @parent_ticket.minor_tickets_association.build(:minor_ticket_id => @item.id)
      association.save!
    end

    def associate_child
      association = @item.minor_tickets_association.build(minor_ticket_id: @child_source_ticket.id)
      association.association_direction = :parent_added_to_child
      association.save!
    end
    def valid_parent_ticket?
      @parent_ticket = current_account.tickets.visible.find_by(display_id: params[:id])

      if @parent_ticket.nil?
        (current_account.ticket_archival? && current_account.archived_tickets.find_by(display_id: params[:id])) ? render_request_error(:cant_perform_action_on_archived_ticket, 403) : (render_request_error :invalid_parent_ticket, 403, id: params[:id])
      elsif @parent_ticket.minor_ticket?# cannot create child to a ticket which itself is a child of other ticket
        render_request_error :parent_ticket_is_child, 403
      end
    end

    def valid_child_ticket?
      @child_source_ticket = current_account.tickets.visible.find_by(display_id: params[:id])
      @child_source_ticket || fetch_archived_entity(params[:id]) || render_request_error(:invalid_child_ticket, 403, id: params[:id])

      if @child_source_ticket&.minor_ticket?
        render_request_error :ticket_already_has_parent, 400
      elsif @child_source_ticket&.major_ticket?
        render_request_error :ticket_is_already_parent, 400
      end
    end

    def child_ticket_creation_allowed_in_it_ws?
      return unless @parent_ticket.workspace.it_like_template? && current_user.business_agent?
      render_request_error :access_denied, 403, id: params[:id]
    end

    def parent_ticket_creation_allowed_in_it_ws?
      return unless @child_source_ticket&.workspace&.it_like_template? && current_user.business_agent?
      render_request_error :access_denied, 403, id: params[:id]
    end

    def associate_parent_attachments
      return unless private_api?
      @render_options =  {
        render_blueprint:{
          blueprint_class: blue_print,
          blueprint_options:{
            view: :related_tickets_view,
            root: :child_ticket
          },
          status: 200
        }
      }

      parent_ids = @parent_ticket.attachment_ids & @attachments
      return if parent_ids.blank?
      parent_attachments = current_account.attachments.where(id: parent_ids)
      attachment_arr = parent_attachments.each_with_object([]) { |attach, arr| arr << {resource: attach.resource} }
      build_normal_attachments @item, attachment_arr
      @attachments -= parent_ids
    end

    def set_render_options_for_create_parent_ticket
      return unless private_api?
      @render_options = {
        render_blueprint: {
          blueprint_class: blue_print,
          blueprint_options: {
            view: :related_tickets_view,
            root: :parent_ticket # Frontend expects this key
          },
          status: 201
        }
      }
    end

    def build_attachments
      associate_attachments(@attachments) if @attachments
      add_cloud_attachments
      build_attachments_from_shared_attachments(@shared_attachments) if @shared_attachments
    end

    def child_ticket_creation_allowed?
      render_request_error :access_denied, 403 unless User.current.privilege?(:edit_ticket_properties) && User.current.has_ticket_permission?(@parent_ticket)
      render_errors(@parent_ticket.errors) if br_action_configured?(:ticket, ADD_CHILD_TICKET, @parent_ticket.workspace_id, true) && br_action_resticted?(@parent_ticket, ADD_CHILD_TICKET)
    end

    def parent_ticket_creation_allowed?
      render_request_error :access_denied, 403 unless User.current.privilege?(:edit_ticket_properties, @child_source_ticket)
    end

    def blue_print
      ::Ticket::TicketBlueprint
    end

    def load_constant
      ::Ticket::ApiTicketConstants
    end

    def action_called?(action)
      @action_called ||= current_action?(action)
    end

    def exclude_unmandated_fields
      field_exclusions = br_unmandate_list
      merge_br_exc_from_form(field_exclusions)
      return unless field_exclusions.present?
      # error_options doesn't contain description errors as RequiredValidator is used to add custom_error_options
      @ticket_validation.errors.delete(:description) if field_exclusions.include?('description_html')
      fields_to_exclude = []
      @ticket_validation.errors.each do |error|
        field_name = error.attribute
        next unless error.options && (error.options[:code] || error.options[:expected_data_type] || error.options[:accepted])
        fields_to_exclude << field_name.to_sym if (error.options[:code] == :missing_field || error.options[:expected_data_type] || error.options[:accepted]) && field_exclusions.include?(::Ticket::ApiTicketConstants::FIELD_MAPPINGS.merge(description: :description_html).fetch(field_name, field_name).to_s)
      end
      fields_to_exclude.each do |field_name|
        @ticket_validation.errors.delete(field_name)
      end
    end

    def valid_after_ui_br_exclusion?
      return true if @ticket_delegator.present? && @ticket_delegator.valid?(action)
      field_exclusions = br_unmandate_list
      exclude_list_from_br = merge_br_exc_from_form(field_exclusions)
      br_error_handler = Ticket::BusinessRuleErrorHandler.new(@ticket_delegator, @item)
      @ticket_delegator.error_options.each do |field_name, err|
        br_error_handler.delete_error_if_allowed(field_name.to_sym) if exclude_list_from_br.include?(::Ticket::ApiTicketConstants::FIELD_MAPPINGS.merge(description: :description_html).fetch(field_name, field_name).to_s)
      end if exclude_list_from_br.present?
      @ticket_delegator.errors.blank?
    end

    def merge_br_exc_from_form(field_exclusions = [])
      token = params['br_validation_excludes']
      return field_exclusions if token.blank?
      exclude_field_hash = JWT.decode(token, '', false, { algorithm: 'HS256' })[0]
      field_list = (exclude_field_hash || {}).values.map { |field| JSON.parse(field) rescue [] }
      field_list.tap(&:flatten!)
      # Ember passing the key as description in the br_validation_excludes JWT but business rules logic based on description_html
      field_list << 'description_html' if private_ember_create_or_update? && field_list.include?('description')
      field_list.tap(&:uniq!)
      field_exclusions = field_exclusions.concat(field_list) if field_list.present?
      field_exclusions
    end

    def render_business_rule_error
      if action == :create || action == :update || action == :properties
        handle_validation_errors
      elsif action == :quick_action
        @response_data = populate_private_api_br_errors(@item.errors[:business_rules])
        render '/response', status: @response_data.delete(:status)
      else
        render_errors(@item.errors)
      end
    end

    def sanitize_params_for_ember
      params[:include] = params[:include].split(',').map!(&:strip) if params[:include]
      return unless private_api? && ember_view?
      if params[:query_hash].present?
        system_format = ::Ticket::TicketFilterQueryHash.new(JSON.parse(params[:query_hash]), current_context).to_system_format
        params[:query_hash] = system_format.to_json
      elsif params[:advanced_query_hash].present?
        system_format = ::Ticket::TicketFilterQueryHash.new(JSON.parse(params[:advanced_query_hash]), current_context, true).to_system_format
        params[:advanced_query_hash] = system_format.to_json
      end
      ParamsHelper.assign_and_clean_params({
        query_hash: :data_hash,
        advanced_query_hash: :advanced_data_hash,
        filter: :filter_name,
        order_type: :wf_order_type,
        order_by: :wf_order
      }, params)
    rescue JSON::ParserError => e
      Rails.logger.error("Error occurred while parsing query hash params with message #{e.message}")
      render_errors({ errors: 'Incorrect query hash'})
    end

    def check_xla_feature_flag
      render_request_error(:resource_not_found, 404) unless Account.current.itsm_ticket_xla_policy?
    end

    def private_index_action?
      @private_index_call ||= private_api? && index? && (ember_view? || is_native_mobile?)
    end

    def check_export_status
      current_running_export_count = 0
      current_account.data_exports.archive_ticket_export.each do |data_export|
        current_running_export_count += 1 unless data_export.completed? or data_export.terminated? or !data_export.last_error.nil?
      end
      return unless current_running_export_count == DataExport::TICKET_EXPORT_LIMIT
      @json_response = { message: I18n.t('export_data.archive_ticket_export.limit_reached', max_limit: DataExport::TICKET_EXPORT_LIMIT) }.to_json
      render '/json_response', status: :found
    end

    def validate_export_params
      params[cname][:date_filter] = params[cname][:date_filter].to_i
      ticket_export_validation = ::Ticket::TicketExportValidation.new(params[cname])
      render_errors(ticket_export_validation.errors, ticket_export_validation.error_options || {} ) unless ticket_export_validation.valid?
    end

  def validate_export_privilege
    ws_filter = get_ws_filter
    ticket_export_role_validator = ::Ticket::TicketExportRoleValidation.new(ws_filter)
    access_denied and return unless ticket_export_role_validator.valid?
    privileged_ws_ids = ticket_export_role_validator.privileged_ws_ids
    sanitize_global_ws_filter(ws_filter, privileged_ws_ids)
  end

  def sanitize_global_ws_filter(ws_filter, privileged_ws_ids)
    return unless Workspace.multi_workspace_mode?
    ws_filter = ws_filter.first
    return unless ws_filter[:value].to_i == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
    ws_filter['value'] = privileged_ws_ids.map(&:to_s)
    ws_filter['operator'] = 'is_in'
  end

  def get_ws_filter
    filter_hash = params[cname][:advanced_data_hash].present? ? params[cname][:advanced_data_hash]['all'] : params[cname][:data_hash]
    filter_hash.is_a?(Array) ? filter_hash.select { |filter| filter['condition'] == 'workspace_id' } : []
  end

    def sanitize_export_params
      params[cname][:skip_fields_check] = true # Added this to avoid the same validation in the tickets_export_worker class
      params[cname][:portal_url] = main_portal? ? current_account.host : current_portal.portal_url
      custom_fields = current_account.ticket_fields_from_cache
      name_mapping = ::Ticket::TicketsValidationHelper.name_mapping(custom_fields)
      ParamsHelper.modify_custom_fields(params[cname][:custom_fields], name_mapping.invert)
      params[cname][:export_type] = cname
      params[cname][:export_fields].merge!(params[cname][:custom_fields])
      ticket_export_delegator = ::Ticket::TicketExportDelegator.new(params, cname)
      render_errors(ticket_export_delegator.errors, ticket_export_delegator.error_options || {} ) and return unless ticket_export_delegator.valid?
      params[cname][:data_hash] = params[cname][:data_hash].present? ? ::Ticket::TicketFilterQueryHash.new(params[cname][:data_hash], export_workspace_context).to_system_format : '[]' # to handle any in created filter case added '[]' if data_hash is nil
      params[cname][:advanced_data_hash] = params[cname][:advanced_data_hash].present? ? ::Ticket::TicketFilterQueryHash.new(params[cname][:advanced_data_hash], export_workspace_context, true).to_system_format : nil
      params[cname][:is_agent_portal] = true
      params[cname][:client_ip] = Thread.current[:client_ip]
      portal_url = WorkspaceStrategies::Helpers::Portal.fetch('host')
      params[cname][:portal_url] = portal_url if portal_url
    end

    # In single workspace mode, use primary workspace for export context since custom fields are stored there
    def export_workspace_context
      Workspace.single_workspace_mode ? Workspace.primary_workspace : current_context
    end

    def params_with_ci
      params.merge(@ci_param || {})
    end

    def parse_filter_params
      begin
        if params[:query].blank? &&
          params[:workspace_id].present?

          params[:query] = "workspace_id:#{params[:workspace_id]}".to_json
        end

        params.require(:query)
        query = params[:query].strip
        parsed_params = JSON.parse(query)
        unless parsed_params.present?
          render_errors(query: 'blank query')
        else
          params[:query] = "(#{parsed_params})"
        end
      rescue Exception => e
        render_errors(query: e.message)
      end
    end

    def self.wrap_params
      ::Ticket::ApiTicketConstants::WRAP_PARAMS
    end

    def render_response(options)
      if options && options.key?(:render_blueprint)
        blueprint_render = options[:render_blueprint]
        render_view(blueprint_render[:blueprint_class], @item, blueprint_render[:status], blueprint_render[:blueprint_options])
      else
        set_time_zone
        view = show? ? :public_show : private_api? ? :private_api_create_and_update : :public_api_create_and_update
        render_view(blue_print, @item, :created, { view: view, root: :ticket, **blueprinter_options }, true) and return if create?
        render_view(blue_print, @item, :ok, { view: view, root: :ticket, **blueprinter_options })
      end
    end

    def delegator_validation
      options = {ticket_fields: @ticket_fields, custom_fields: @custom_fields, category_fields: @category_fields,
      assets: @associate_ci, impacted_services: @associated_impacted_services, associate_problem_id: @associate_problem_id, change_initiating_ticket: @change_initiating_ticket,
      change_initiated_by_ticket: @change_initiated_by_ticket, ember_api: (ember_source? || is_native_mobile?), bypass_mandatory: params[:bypass_mandatory] || from_channel_api?, action: params[:action],
      changes_initiated_by_ticket: @changes_initiated_by_ticket , changes_initiating_ticket: @changes_initiating_ticket
      }
      options = options.merge(requested_for_id: @requested_for) if @item.service_request? && defined?(@requested_for)
      options = options.merge(current_context: current_context)
      @ticket_delegator = delegator.new(@item, options)
    end

    def check_and_nullify_nested_levels
      custom_field_hash = params[cname][:custom_field]
      nullify_custom_nested_fields custom_field_hash if custom_field_hash.present?
      if params[cname].key?(:category)
        params[cname][:sub_category] = nil unless params[cname].key?(:sub_category)
        params[cname][:item_category] = nil unless params[cname].key?(:item_category)
      elsif params[cname].key?(:sub_category)
        params[cname][:item_category] = nil unless params[cname].key?(:item_category)
      end
    end

    def nullify_custom_nested_fields(custom_field_hash)
      nested_field_info = ::Ticket::TicketsValidationHelper.nested_fields(current_context: current_context)
      nested_field_info.each do |nested_field|
        if custom_field_hash.key?(nested_field[:level1])
          custom_field_hash[nested_field[:level2]] = nil unless custom_field_hash.key?(nested_field[:level2])
          custom_field_hash[nested_field[:level3]] = nil unless nested_field[:level3].nil? || custom_field_hash.key?(nested_field[:level3])
        elsif custom_field_hash.key?(nested_field[:level2])
          custom_field_hash[nested_field[:level3]] = nil unless nested_field[:level3].nil? || custom_field_hash.key?(nested_field[:level3])
        end
      end
    end

    def render_private_api_index
      @selected_columns = @personalised_columns_view ? @personalised_columns_view.data_set["columns"].symbolize_keys! : {}
      items = fetch_data_for_table_ui
      load_archived_tickets and return if archived_view?
      render_search_error and return if @error_msg
      editable_ids = @items.each_with_object([]) do |item, editable_ids|
        editable_ids << item.display_id if User.current.privilege?(:edit_ticket_properties, item)
      end
      pagy_obj = defined?(@pagy) ? @pagy : @es_filter_obj
      preload_lookup_data if cname.eql?('ticket')
      preload_skills = preload_skills_data if preload_skills?
      meta = build_meta(pagy_obj, editable_ids)
      blueprint_options = { view: :table_ui_private, root: :tickets, include: params[:include], meta: meta, selected_columns: @selected_columns.keys.map(&:to_s), preloaded_skills: preload_skills, safe_rendering: true }
      status = @timeout_error_msg ? 206 : 200
      render_view(blue_print, @items, status, blueprint_options)
    end

    def build_meta(pagy_obj, editable_ids)
      meta = { offset: pagy_obj.offset, has_next: pagy_obj.next.present?, editable_ids: editable_ids }
      if @timeout_error_msg
        meta[:search_error] = true
      elsif @es_filter_obj
        meta[:count] = @es_filter_obj.count
      end
      meta
    end

    def fetch_count_from_es
      begin
        false_positive = current_account.ticket_count_from_db? or params[:filter_name].eql?("ml_predicted")
        raise params[:filter_name] if false_positive
        items_count = Dashboard::Widgets::SearchServiceTrendCount.new(trends: [{view: params[:filter_name],
            module_type: archived_view? ? Dashboard::Constants::MODULE_NAME_VS_TYPE[:archived_ticket] : Dashboard::Constants::MODULE_NAME_VS_TYPE[:ticket],
            data_hash: (params[:filter_name].blank? || params[:unsaved_view] || params[:data_hash] ) ? decoded_data_hash : nil }]).fetch_count["total"]
      rescue => e
        NewRelic::Agent.notice_error(e) unless false_positive
        items_count = fetch_data_for_table_ui
      end
      @response_data = { tickets: [], count: items_count }
      render '/response'
    end

    def render_public_api_index
      filter_archived_tickets and return if Account.current.ticket_archival? && params[:filter].eql?('archived')
      include_arr = [:ticket_body, :flexifield, :schema_less_ticket, :itil_ticket, :multi_select_values, :ticket_additional_data, :non_filterable_data, :task_dependency]
      view = :table_ui_public
      # handling private_api here for maintaining backward compatibility for accounts not in ember. once all accounts are in ember, this check can be removed.
      if private_api?
        include_arr.delete(:ticket_body)
        include_arr << :ticket_status << :ticket_states
        view = :table_ui_private
      end
      (params[:include] - %w(skill)).each { |assoc| include_arr << (::Ticket::ApiTicketConstants::INCLUDE_PRELOAD_MAPPING[assoc] || assoc.to_sym) } if params[:include]
      @items = tickets_filter.preload(include_arr)
      @items = paginate_items(@items)
      preload_lookup_data if cname.eql?('ticket')
      preload_skills = preload_skills_data if preload_skills?
      blueprint_options = { view: view, root: :tickets, include: params[:include], gl_context: global_context_only?, preloaded_skills: preload_skills }
      render_view(blue_print, @items, 200, blueprint_options)
    end

    def filter_archived_tickets
      @items = current_account.archived_tickets.where(add_workspace_context).permissible(User.current).order(order_clause)
      @items = paginate_items(@items)
      preload_skills = preload_skills_data if preload_skills?
      blueprint_options = { view: :archive_table_ui_private, root: :tickets, preloaded_skills: preload_skills, safe_rendering: true }
      render_view(blue_print, @items, :ok, blueprint_options)
    end

    def preload_lookup_data
      @selected_columns ||= Account.current.all_ticket_lookup_fields(exclude_archived: true).values.collect { |field| field.name.to_sym }.compact
      load_lookup_data
    end

    def preload_skills_data
      return unless @items.any?
      skill_ids = @items.filter_map(&:skill_id).uniq
      return {} if skill_ids.empty?
      skills = ::SkillCore::Services::PublicInterface.load_skills(skill_ids)
      skills.index_by { |skill| skill[:id] }
    end

    def set_render_options
      @render_options =  {
        render_blueprint:{
          blueprint_class: blue_print,
          blueprint_options:{
            view: :private_properties_show,
            select_fields: [],
            type_cast_num_to_str: ember_source?,
            root: :ticket,
            type_change: params.include?('type')
          },
          status: 200
        }
      }
    end

    def redirection_meta_for_ember
      @render_options[:render_blueprint][:blueprint_options][:meta] = {
        reload: !current_user.privilege?(:edit_ticket_properties, @item),
        redirect: (@item.restricted_in_helpdesk?(current_user) || !current_user.has_ticket_permission?(@item))
      }
    end

    def ember_view?
      return @ember_enabled if defined?(@ember_enabled)
      @ember_enabled = cname.eql?('ticket') # Returns false for controllers inherited from this controller.
    end

    def admin_module
      Workspace.multi_workspace_mode? && params[:workspace_id].present? && (current_action?('api_form_fields') || current_action?('fetch_drop_down_values'))
    end

    def validatable_workspace_id
      return ticket_object.workspace_id if current_action?('field_suggestion')
      # changing it to nil, as ACL check need not be done for local transactional modules with global_workspace context.
      params[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID if params[:workspace_id].to_s.eql?(Workspace::WORKSPACE_DISPLAY_ID_ZERO.to_s)
      ((params[:workspace_id]&.to_s == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s) || current_action?('move_workspace')) ? nil : params[:workspace_id]
    end

  def validate_move_ws
    params[cname] = params[cname].permit(:ids, :workspace_id, :group_id, :responder_id)
  end

  def validate_move_ws_for_msp
    permitted_params = Account.current.msp_client_acl? ? %i[ids workspace_id requester_id group_id responder_id] : %i[ids workspace_id requester_id]
    params[cname] = params[cname].permit(permitted_params)
  end

    def workspace_fields
      return [] unless Workspace.multi_workspace_mode?
      ::Ticket::ApiTicketConstants::WORKSPACE_FIELD
    end

    def add_workspace_context
      return {} if global_context_only?
      { workspace_id: params[:workspace_id] || Workspace.primary_workspace_display_id }
    end

    def global_context_only?
      @global_context_only ||= Workspace.multi_workspace_mode? && (%w(new_and_my_open updated_since archived).include?(params[:filter]) || params[:workspace_id].to_i == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
    end

    def sanitize_search_params
      return if RequestStore.store[:tickets_filter_workspace].global_workspace?
      ws_id = RequestStore.store[:tickets_filter_workspace].display_id
      @parsed_params << " AND (workspace_id:#{ws_id})"
    end

    def workspace_context
      return super if !update?
      @item.workspace_id
    end

    def archived_view?
      defined?(@archived_view) ? @archived_view : @archived_view = params[:filter_name] == "archived_tickets"
    end

    def load_archived_tickets
      begin
        config_data = Config.archival
        archive_period = (config_data&.config && config_data.config[:archive_ticket_after]) || ::Archival::ArchivalConstants::DEFAULT_ARCHIVE_PERIOD

        preload_skill = preload_skills_data if preload_skills?
        meta = { offset: @pagy.offset, has_next: @pagy.next.present?, archive_ticket_after: archive_period }
        blueprint_options = { view: :archive_table_ui_private, root: :tickets, include: params[:include], meta: meta, preloaded_skills: preload_skill, safe_rendering: true }
        render_view(blue_print, @items, :ok, blueprint_options)
      rescue Exception => e
        Rails.logger.error "#{e.message}\n#{e.backtrace.join("\n\t")}"
        NewRelic::Agent.notice_error(e, {description: 'Archived Tickets fetch issue'})
        render_service_errors
      end
      true
    end

  def from_channel_api?
    false
  end

    def accessible_draft_workspace
      return if params[:workspace_id].blank?
      return unless current_context.try(:draft?) && (Workspace.fetch_accessible_workspace_ids.exclude?(current_context.try(:display_id)))
      @item.errors.add(:workspace, 'workspace not accessible')
      render_custom_errors(@item)
    end

    def copilot_model_properties
      {
        id: User.current.id,
        feature_type: COPILOT::FEATURE_TYPES[:TFS],
        feature_type_id: Freddy::CopilotConstants::FEATURE_TYPE_IDS[:ticket_field_suggester],
        action: COPILOT::TFS_ACTIONS[:SUGGESTION_AVAILABLE],
        module_id: @item.id,
        module_name: 'Ticket',
        copilot_usage_workspace: @item.workspace_id
      }
    end

    def get_private_ember_update_api_fields
      fields = ::Ticket::ApiTicketConstants::TICKET_PRIVATE_API_UPDATE_FIELDS
      fields | (@item.service_request? ? ::Ticket::ApiTicketConstants::SR_EDIT_FIELDS : ::Ticket::ApiTicketConstants::INC_EDIT_FIELDS)
    end

    def permit_admin_supported_fields?
      create? && (current_user.is_admin? || current_user.is_account_admin?) && !private_api? && !is_native_mobile?
    end

    def permit_incident_update_fields?
      action_required.eql?('update') && (params[cname]['type'] || @item.ticket_type).eql?('Incident')
    end

    def permit_sr_requested_for_fields?
      (action_required.eql?('update') || private_ember_create_api?) && TicketConstants.request_ticket_type?(params[cname]['type'] || (!create? && @item.ticket_type))
    end

    def fetch_associate_ci_fields
      ParamsHelper.hash_like?(params[cname][:associate_ci]) ? ::Ticket::ApiTicketConstants::ASSOCIATE_CI_HASH_FIELD : ::Ticket::ApiTicketConstants::ASSOCIATE_CI_SCALAR_FIELD
    end

def validate_suggested_category_fields(suggested_fields)
  category_value = suggested_fields['category']
  subcategory_value = suggested_fields['sub_category']
  itemcategory_value = suggested_fields['item_category']

  category_data = category_choices[category_value]

  if category_data.nil?
    suggested_fields.except!('category', 'sub_category', 'item_category')
  else
    effective_category_data = current_category_data || category_data
    subcategory_data = effective_category_data[subcategory_value]
    if subcategory_data.nil?
      suggested_fields.except!('sub_category', 'item_category')
    else
      effective_subcategory_data = current_subcategory_data(effective_category_data) || subcategory_data
      suggested_fields.delete('item_category') unless effective_subcategory_data.include?(itemcategory_value)
    end
  end

  suggested_fields
end

def current_category_data
  return if @item.category.blank?
  category_choices[@item.category]
end

def current_subcategory_data(category_data)
  return if @item.sub_category.blank?
  category_data[@item.sub_category]
end

    def category_choices
      @category_choices ||= current_account.shared_picklist_value_from_cache.each_with_object({}) do |category, category_hash|
        category_hash[category[:value]] = category[:nested_options].each_with_object({}) do |sub_category, sub_category_hash|
          sub_category_hash[sub_category[:value]] = sub_category[:nested_options].map { |item_category| item_category[:value] }
        end
      end
    end

    def push_copilot_reports
      Freddy::GenerativeAi::PushToCentral.new(model_properties: copilot_model_properties).call
    end

    def send_tfs_suggestion_logs
      log_copilot_metrics(event_type: COPILOT::TFS_ACTIONS[:SUGGESTION_AVAILABLE], context_type: COPILOT::CONTEXT_TYPES[:TICKET_FIELD_SUGGESTER], ticket_ids: @item.display_id, extra_params: { initiated_by: current_user.id })
      push_copilot_reports
    end

  def preload_skills?
    params[:include]&.include?('skill') && current_account.itsm_irp_agent_skills?
  end

  def send_summary_logs
    return unless params[cname][:summary]
    if params[cname][:summary].empty?
      event_type = COPILOT::SUMMARY_ACTIONS[:TICKET_SUMMARY_DELETED]
      context_type = COPILOT::CONTEXT_TYPES[:TICKET_SUMMARY]
      log_copilot_metrics(event_type: event_type, context_type: context_type, ticket_ids: @item.display_id, extra_params: {freddy_message_id: @item.freddy_message_id, initiated_by: current_user.id})
      send_copilot_analytics(action: event_type, ticket: @item, context_type: context_type)
    else
      context_type = COPILOT::CONTEXT_TYPES[:TICKET_SUMMARY]
      event_type = COPILOT::SUMMARY_ACTIONS[:TICKET_SUMMARY_UPDATED_MANUALLY]
      log_copilot_metrics(event_type: event_type, context_type: context_type, ticket_ids: @item.display_id, extra_params: {freddy_message_id: @item.freddy_message_id, initiated_by: current_user.id, summary: params[cname][:summary]})
      send_copilot_analytics(action: event_type, ticket: @item, context_type: context_type)
    end
  end

  def send_resolution_notes_logs
    return if @response_suggested.blank?
    event_type = COPILOT::RN_ACTIONS[:SUGGESTED_RESPONSE_ACCEPTED]
    context_type = COPILOT::CONTEXT_TYPES[:TICKET_RESOLUTION_NOTES]
    log_copilot_metrics(event_type: event_type, context_type: context_type, ticket_ids: @item.display_id, extra_params: { initiated_by: current_user.id })
    send_copilot_analytics(action: event_type, ticket: @item, context_type: context_type)
  end

  def can_auto_start_timer?
    self.class.name.eql?('Ticket::TicketsController')
  end

  def validate_translation_ux_edit!
    err = Ticket::TranslationUx::ApiValidations.validate_translation_ux_edit(
      account: current_account,
      user: User.current,
      ticket: @item
    )
    render_request_error(err[0], err[1], err[2] || {}) if err
  end

    # Since wrap params arguments are dynamic & needed for checking if the resource allows multipart, placing this at last.
    wrap_parameters(*wrap_params)
end
