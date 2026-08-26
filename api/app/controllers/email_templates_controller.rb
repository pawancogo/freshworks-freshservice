# frozen_string_literal: true

# Generic controller to fetch email templates
# Route is not associated with this controller
class EmailTemplatesController < ApiApplicationController
  before_action :validate_filter_params, :load_object

  def show
    render_view(EmailNotificationBlueprint, @item, 200, { view: :private_api_show, root: :email_template, agent_notification: agent_notification? })
  end

  def admin_module
    return super unless global_workspace_with_journey_notification?
    true
  end

  private

  def global_workspace_with_journey_notification?
    Itil::EmailNotification::EMAIL_NOTIFICATION_RANGE[:journey].include?(params[:id].to_i)
  end

  def validate_filter_params
    email_template_filter_validation = EmailTemplateFilterValidation.new(params, nil, true)
    render_errors(email_template_filter_validation.errors, email_template_filter_validation.error_options) unless email_template_filter_validation.valid?
  end

  def scoper
    WorkspaceStrategies::Helpers::EmailNotification.fetch('scoper', current_context).includes(:dynamic_notification_templates)
  end

  def load_object
    load_template
    load_dynamic_template unless default_locale?
  end

  def load_template
    @item = scoper.find_by!(notification_type: params[:id])
  end

  def load_dynamic_template
    type = agent_notification? ? DynamicNotificationTemplate::CATEGORIES[:agent] : DynamicNotificationTemplate::CATEGORIES[:requester]
    dynamic_template = @item.return_template(type, params[:language]).first
    return if params[:default_lang_fallback] && dynamic_template.nil?
    return @item = dynamic_template if dynamic_template
    log_and_render_404
  end

  def agent_notification?
    params[:agent_notification] == 'true'
  end

  def default_locale?
    params[:language].blank? || params[:language].eql?(current_account.language)
  end
end
