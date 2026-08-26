class Admin::DynamicNotificationTemplatesController < Admin::AdminController
  include LiquidSyntaxParser

  before_action :validate_notification_content, :validate_liquid, :load_item

  def update
    if @errors.present?
      flash_msg = @errors.uniq.join("<br>").html_safe
      render :json => { :success => false, :msg => flash_msg }
    else
      if @dynamic_notification.update(params[:dynamic_notification_template])
        flash[:notice] = t(:'flash.email_notifications.update.success')
      else
        flash[:notice] = t(:'flash.email_notifications.update.failure')   
      end
      render :json => { :success => true, :url => redirect_url }
    end
  end

  private

  def load_item
    @dynamic_notification = (params[:id].blank?) ? current_account.dynamic_notification_templates.new : 
      current_account.dynamic_notification_templates.find_by(id: params[:id])
    redirect_to redirect_path, :flash => { :notice => t('email_notifications.page_not_found') } if @dynamic_notification.nil?
  end

  def validate_liquid
    ["subject".freeze, "description".freeze].each do |suffix|
      syntax_rescue(params[:dynamic_notification_template]["#{suffix}"])
    end
  end

  def redirect_url
    language = DynamicNotificationTemplate::LANGUAGE_MAP_KEY[params[:dynamic_notification_template][:language].to_i].to_s
    url_params = {:id => params[:dynamic_notification_template][:email_notification_id], :type => template_type}
    "#{redirect_path(url_params)}##{language}"
  end

  def template_type
    notfn = @dynamic_notification.email_notification
    if notfn.reply_template?
      "reply_template"
    elsif @dynamic_notification.category == DynamicNotificationTemplate::CATEGORIES[:agent]
      "agent_template"
    else
      "requester_template"
    end
  end

  def redirect_path(url_params = nil)
    url_params ? resource_locator('email_notifications', :index, **url_params) : resource_locator('email_notifications', :index)
  end

  def extract_subject_and_message
    dynamic_notfn = params[:dynamic_notification_template]
    return dynamic_notfn["subject"], dynamic_notfn["description"]
  end

  def validate_notification_content
    subject, message = extract_subject_and_message
    return if !(subject.present? && message.present?)
    Email::AntiSpam.template_contains_spam?(subject, message, params[:id])
  end

  def allowed_permit_action?
    action.eql?(:update)
  end

  def permit_cname
    :dynamic_notification_template
  end

  def accessible_permit_keys
    [:language, :category, :active, :email_notification_id, :subject, :outdated, :description]
  end
end 
