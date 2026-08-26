# frozen_string_literal: true
class ServiceBot::ExperienceHandler::Slack::HomeTab::ApprovalFilter
  include ServiceBot::ExperienceHandler::Slack::HomeTab::Paginate
  include ServiceBot::ExperienceHandler::Slack::HomeTab::AuthUrlHelper
  def initialize(params:)
    @params = params
  end

  def call
    load_home_page
  end

  private

  def load_home_page
    {
      'type': 'VIEW_PUBLISH',
      'user_id': profile_unique_id,
      'user_id_type': 'PROFILE_UNIQUE_ID',
      "view": SlackBlockKitBuilder.new(template: :user_app_home, params: template_params).render
    }
  end

  def template_params
    Account.current.approvals_writes_to_service? ? paginated_approvals_from_service : paginated_approvals_from_db
  end

  def paginated_approvals_from_db
    pagy, paginated_items = paginated_results
    {
      filter_type: 'approvals',
      approvals: approval_list(paginated_items),
      meta: {
        show_next_button: pagy.next.present?,
        show_previous_button: pagy.prev.present?,
        to: pagy.to, from: pagy.from,
        prev_page: pagy.prev,
        next_page: pagy.next
      }.merge(common_template_params)
    }
  end

  def paginated_approvals_from_service
    approvals, pagination_info = paginated_pending_approvals.values_at(:approvals, :meta)
    {
      filter_type: 'approvals',
      approvals: approval_list(approvals),
      meta: {
        show_next_button: pagination_info[:next_page],
        show_previous_button: pagination_info[:prev_page],
        to: pagination_info[:to],
        from: pagination_info[:from],
        prev_page: pagination_info[:prev_page],
        next_page: pagination_info[:next_page],
      }.merge(common_template_params)
    }
  end

  def approval_list(paginated_items)
    Itil::ApprovalBlueprint.render_as_hash(paginated_items, view: :service_bot_home_tab_approval_filter_view, options: {page: page})
  end

  def paginated_results
    paginate_items(Account.current.approvals.includes(:approvable).itil_approvals(User.current.id).requested_approvals.newest)
  end

  def paginated_pending_approvals
    ServiceBot::Approval::ServiceHandler.new(options: { page: page }).pending_approvals_with_meta
  end
end
