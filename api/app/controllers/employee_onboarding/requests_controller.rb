# frozen_string_literal: true

class EmployeeOnboarding::RequestsController < ApiApplicationController
  include OnboardingRequestBuilder
  include OnboardingHelper
  include SanitizeSerializeValues
  include OnboardingLookupHelper

  skip_before_action :load_object, :build_object

  around_replica_for(actions: %i[index show form tickets])
  before_action :sanitize_amp_html_params, only: [:create]
  before_action :validate_params, only: [:create, :update]
  before_action :valid_eob_setup?, :can_raise_request?
  before_action :load_request, :requester_accessibility?, only: [:show, :tickets]

  def index # need to handle optimized queries
    items = paginate_items(scoper.includes(:actor_data).visible_to_user(@requester, CREATED_BY_ALL))
    preload_lookup_fields(items)
    render_view(EmployeeOnboarding::RequestBlueprint, items, 200, {view: :skeleton, root: :onboarding_requests})
  end

  def show
    preload_lookup_fields([@request])
    render_view(EmployeeOnboarding::RequestBlueprint, @request, 200, {view: :summary, root: :onboarding_request, lookup_meta: true})
  end

  def create
    validate_params
    build_onboarding_request
    if @onboarding_request.save
      render_view(EmployeeOnboarding::RequestBlueprint, @onboarding_request, 201, {view: :summary, root: :onboarding_request, lookup_meta: true})
    else
      render_custom_errors(@onboarding_request)
    end
  end

  def form
    render_view(ServiceFormFieldBlueprint, @onboarding_form.actor_form.active_fields, 200, {view: :public_api_show, root: :fields})
  end

  def tickets
    @tickets = []
    page = (params[:page] || 1).to_i
    if @request.in_progress? && (parent_ticket = @request.ticket.try(:from_non_archived_ws))&.visible?
      @tickets << parent_ticket if page == 1
      parent_ticket.minor_tickets.exclude_archived_ws.visible.paginate(per_page: 10, page: page).each { |c_tkt| @tickets << c_tkt }
    end
    render_view(EmployeeOnboarding::RequestBlueprint, @tickets, 200, view: :tickets, root: :onboarding_tickets)
  end

  private

  def validate_params
    @onb_params = HashWithIndifferentAccess.new({'requester_email' => requester_email,
      'onb_fields' => construct_fields})
    onboarding_request = EmployeeOnboarding::RequestValidation.new(@onb_params)
    render_custom_errors(onboarding_request, true) unless onboarding_request.valid?(action_name.to_sym)
  end

  def construct_fields
    sanitize_value(params[cname]['fields']) || {}
  end

  def set_custom_errors(item)
    item.error_options.symbolize_keys! if item.try(:error_options)
  end

  def load_request
    @request = scoper.find_by(display_id: params[:id])
    log_and_render_404 unless @request
  end

  def requester_accessibility?
    render_request_error(:access_denied, 403) unless @requester.admin_tasks || (@request.requester_id == @requester.id)
  end

  def form_name
    'employee_onboarding_form'
  end
end
