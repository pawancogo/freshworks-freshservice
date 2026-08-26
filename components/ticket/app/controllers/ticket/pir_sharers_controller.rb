# frozen_string_literal: true

module Ticket
  class PirSharersController < Ticket::ApplicationController
    include ::Helpdesk::Permission::Ticket

    # Parent ApiApplicationController runs before_action :load_object before child callbacks; our #load_object
    # depends on @ticket from #load_parent. Skip the default hook (same pattern as other nested ticket controllers).
    skip_before_action :load_object

    # check_privilege is registered when Authority::ControllerHelpers is included (before ApiApplicationController’s
    # before_load_object / load_object chain), so it cannot be “delayed” by overriding before_load_object alone.
    # index/create also skip that chain entirely (ApiConstants::LOAD_OBJECT_EXCEPT). We re-run check_privilege after
    # our load_parent/load_object so @item (PIR) exists for allowed_to_access? (FS-364873).
    skip_before_action :check_privilege

    # Skip build_object as we don't use standard Rails resource creation pattern
    skip_before_action :build_object, only: [:create]

    # Skip parent's validate_params/sanitize_params to control order
    # We need: auth → load_parent → load_object → privilege → validate → sanitize
    # (Our validate_params needs @item for business validations like published? check)
    skip_before_action :validate_params, only: [:create]
    skip_before_action :sanitize_params, only: [:create]

    # Load ticket first (establishes shard context), then PIR from ticket association
    before_action :load_parent
    before_action :load_object, only: [:index, :create, :destroy, :all]
    # check_privilege re-registered after load_object so allowed_to_access? has @item (PIR) available.
    before_action :check_privilege, only: [:index, :create, :destroy, :all]

    # Re-add sanitize/validate AFTER load_object (so @item is available)
    before_action :validate_params, only: [:create]
    before_action :sanitize_params, only: [:create]

    # For destroy, parent doesn't call validate_params, so we add it explicitly
    before_action :validate_destroy_params, only: [:destroy]

    # POST /api/_/tickets/:ticket_id/post-incident-reports/:post_incident_report_id/sharers
    # Request body: { "pir_sharer": { "sharer_ids": "123,456", "email_content": "..." } }
    def create
      result = Ticket::PirSharingService.new(
        pir: @item,
        params: sanitized_create_params
      ).call

      if result.success?
        head :ok
      else
        render_errors(result.errors, status: result.status || :unprocessable_entity)
      end
    end

    # GET /api/_/tickets/:ticket_id/post-incident-reports/:post_incident_report_id/sharers
    # Query params: ?fields=id,name&q=search&page=1&per_page=30&order_by=agent&order_type=desc
    def index
      # Handle fields parameter for selective field rendering
      if params[:fields].present?
        render_selective_fields
      else
        render_full_sharers
      end
    end

    # DELETE /api/_/tickets/:ticket_id/post-incident-reports/:post_incident_report_id/sharers
    # Query params: ?sharer_ids=123,456
    def destroy
      result = Ticket::PirRevokeService.new(
        pir: @item,
        sharer_ids: sanitized_destroy_params
      ).call

      if result.success?
        head :no_content
      else
        render_errors(result.errors, status: result.status || :unprocessable_entity)
      end
    end

    # DELETE /api/_/tickets/:ticket_id/post-incident-reports/:post_incident_report_id/sharers/all
    def all
      result = Ticket::PirRevokeAllService.new(
        pir: @item,
        revoked_by: api_current_user
      ).call

      if result.success?
        head :no_content
      else
        render_errors(result.errors, status: :unprocessable_entity)
      end
    end

    private

    def render_selective_fields
      requested_fields = params[:fields].split(',').map(&:strip).map(&:to_sym)

      (requested_fields == [:id]) ? render_id_only_response : render_paginated_selective_response(requested_fields)

      render '/response'
    end

    def render_full_sharers
      pagy_obj, sharers, total_count = paginate_sharers

      # Single iteration: extract users and build created_at map
      users = []
      created_at_map = {}
      sharers.each do |sharer|
        users << sharer.user
        created_at_map[sharer.user.id] = sharer.created_at
      end

      @response_data = {
        sharers: UserBlueprint.render_as_hash(users, view: :pir_sharer_fields, created_at_map: created_at_map),
        meta: build_meta(pagy_obj, total_count)
      }

      render '/response'
    end

    def build_sharers_query
      # Filter out deactivated users (deleted/blocked)
      query = @item.sharers.joins(:user).includes(:user)
                   .where(PirSharersConstants::ACTIVE_USERS_FILTER)
      query = apply_search_filter(query)
      apply_ordering(query)
    end

    def apply_search_filter(query)
      return query if params[:q].blank?

      search_term = "%#{ActiveRecord::Base.sanitize_sql_like(params[:q])}%"
      query.where(PirSharersConstants::SEARCH_QUERY, search_term, search_term)
    end

    def apply_ordering(query)
      order_field = params[:order_by] || PirSharersConstants::DEFAULT_ORDER_FIELD
      order_direction = params[:order_type] || PirSharersConstants::DEFAULT_ORDER_DIRECTION

      if order_field == PirSharersConstants::ORDER_BY_AGENT
        query.order("#{PirSharersConstants::USERS_TABLE}.#{PirSharersConstants::USER_FIELDS[:agent]} #{order_direction}")
      else
        query.order("#{PirSharersConstants::SHARERS_TABLE}.#{order_field} #{order_direction}")
      end
    end

    def load_parent
      @ticket = current_account.tickets.visible.permissible(current_user).find_by(display_id: params[:ticket_id])
      log_and_render_404 unless @ticket
    end

    # Load PIR from ticket association (shard-aware)
    def load_object
      @item = @ticket.post_incident_report
      log_and_render_404 unless @item && @item.display_id == params[:post_incident_report_id].to_i
    end

    # Privileges are checked against the loaded PIR (@item) so UserAclValidator resolves workspace from
    # @item.workspace_id instead of falling back to Workspace.current (FS-364873).
    # && is intentional: both privileges are always granted together in the UI; requiring both is the correct
    # security posture and matches the original access model for PIR sharers.
    def allowed_to_access?
      api_current_user.privilege?(:create_post_incident_report, @item) &&
        api_current_user.privilege?(:manage_post_incident_report, @item)
    end

    # ====================
    # VALIDATION & SANITIZATION FLOW
    # ====================

    # FOR POST (CREATE):
    # Parent calls: validate_params → sanitize_params
    # We override both to handle PIR sharer logic

    # At this point, params are RAW from request: { "pir_sharer": { "sharer_ids": "123,456", "email_content": "..." } }
    def validate_params
      # Return 400 if request body is missing
      return render_request_error(:missing_params, 400) if params[cname].blank?

      # STEP 1: Permit params (still as strings)
      permitted_params = params.require(cname).permit(:sharer_ids, :email_content)

      # STEP 2: Validate (validation class expects strings and does ALL validation including restricted groups)
      validation = Ticket::PirSharersValidation.call(permitted_params, action_name, @item)
      render_errors(validation.errors, validation.error_options) unless validation.valid?
    end

    # At this point, params have been validated as strings AND validated for restricted groups
    def sanitize_params
      return unless params[cname].present? && params[cname][:sharer_ids].present?

      # Convert sharer_ids from comma-separated string to array
      # No filtering here - validation already ensured all IDs are valid
      sharer_ids = params[cname][:sharer_ids].split(',').map(&:strip).map(&:to_i)

      params[cname][:sharer_ids] = sharer_ids
    end

    # FOR GET (INDEX):
    # Parent calls: validate_filter_params
    # At this point, params are query params: { fields: "id,name", q: "search", page: "1", ... }
    def validate_filter_params
      super([:ticket_id, :post_incident_report_id, :fields, :q])

      # validate using our custom Index validation class
      validation = Ticket::PirSharersValidation.call(params, action_name, @item)
      render_errors(validation.errors, validation.error_options) unless validation.valid?
    end

    def validate_destroy_params
      # STEP 1: Permit ALL params (query + route)
      # It doesn't automatically permit route params for DELETE with query params
      params.permit(:sharer_ids, :ticket_id, :post_incident_report_id, *ApiConstants::DEFAULT_PARAMS)

      # STEP 2: Extract only the param we want to validate (sharer_ids)
      validation_params = params.slice(:sharer_ids)

      # STEP 3: Validate
      validation = Ticket::PirSharersValidation.call(validation_params, action_name, @item)
      render_errors(validation.errors, validation.error_options) unless validation.valid?
    end

    # After sanitize_params runs, params[cname][:sharer_ids] is already an array
    def sanitized_create_params
      params[cname].slice(:sharer_ids, :email_content)
    end

    # For destroy, convert comma-separated string to array
    def sanitized_destroy_params
      params[:sharer_ids]&.split(',')&.map(&:strip)&.map(&:to_i) || []
    end

    def cname
      'pir_sharer'
    end

    def render_id_only_response
      # When only 'id' is requested, return id and created_at without pagination
      # Filter out deactivated users (deleted/blocked)
      sharers = @item.sharers.joins(:user)
                     .where(PirSharersConstants::ACTIVE_USERS_FILTER)
                     .pluck(:user_id, :created_at)
      @response_data = {
        sharers: sharers.map { |user_id, created_at| { id: user_id, created_at: created_at } }
      }
    end

    def render_paginated_selective_response(requested_fields)
      pagy_obj, sharers, total_count = paginate_sharers

      @response_data = {
        sharers: sharers.map { |sharer| build_user_fields(sharer.user, sharer.created_at, requested_fields) },
        meta: build_meta(pagy_obj, total_count)
      }
    end

    def build_user_fields(user, created_at, requested_fields)
      # Always include created_at along with requested fields
      fields = requested_fields.index_with do |field|
        map_user_field(user, field)
      end
      fields[:created_at] = created_at
      fields
    end

    def map_user_field(user, field)
      case field
      when :id then user.id
      when :name then user.name
      when :email then user.email
      when :avatar_url then user.avatar_url
      when :agent then user.agent?
      end
    end

    def paginate_sharers
      sharers_query = build_sharers_query
      # Use database-level pagination instead of loading all records into memory
      # Single count query + paginated query is more efficient than loading all records
      total_count = sharers_query.count(:all)
      pagy_obj, items = pagy(sharers_query, page: ((page < 1) ? 1 : page), items: per_page, count: total_count)
      [pagy_obj, items, total_count]
    end

    def build_meta(pagy_obj, total_count)
      {
        current: pagy_obj.page,
        prev: pagy_obj.prev,
        next: pagy_obj.next,
        last: pagy_obj.last,
        total_count: total_count
      }
    end
  end
end
