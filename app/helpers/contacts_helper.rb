module ContactsHelper

	include ContactsCompaniesHelper
  include UserEmailsHelper
  include Helpdesk::TagsHelper
  include Marketplace::ApiHelper
  include UsersProfileHelper

  def contact_fields
    if current_account.freshid_org_v2_enabled?
      non_freshid_fields
    else  
    @user.helpdesk_agent? ? current_account.contact_form.default_contact_fields : current_account.contact_form.contact_fields
    end
  end

  def get_required field
    return field.required_for_agent unless current_account.freshid_org_v2_enabled?
    if field.name.eql?("email")
      false
    elsif field.name.eql?("last_name")
      true
    else
      field.required_for_agent
    end
  end

  def view_contact_fields
    reject_fields = [:default_first_name, :default_last_name, :default_job_title, :default_description, :default_tag_names, :default_time_format]
    reject_fields.push(:default_department, :default_reporting_manager, :default_address, :default_time_zone, :default_language, :default_location_id, :default_vip_user)
    view_contact_fields = non_freshid_fields.reject do |item|
      field_value = (field_value = @user.send(item.name)).blank? ? item.default_value : field_value
      if item.field_type.to_s.include? "custom"
        reject_fields.include?(item.field_type)
      else
        (reject_fields.include? item.field_type) || field_value.blank?
      end
    end
  end

  def user_activities
    activities = @user_tickets + @user.recent_posts
    activities = activities.sort_by {|item| -item.created_at.to_i}
    activities = activities.take(10)
  end

  def render_user_email_field field
    return if current_account.freshid_org_v2_enabled? && @user.secondary_emails.blank?
    output = []
    output << %(<ul class="user-email-bullet">)
    @user.user_emails.each do |mail|
      next if mail.primary_role && current_account.freshid_org_v2_enabled?
      output2 = <<-HTML
        <p class="primary_email_text">#{h(mail.email)}</p>
      HTML
      output3 = <<-HTML
        <p class="verify">#{link_to_remote t('contacts.verify_link'), 
        :url => {:controller => "itil/requesters", :id => params[:id], :action => "verify_email", :email_id => mail.id.to_s},
        :method => :put, :loading => "jQuery('[data-verify-id=#{mail.id}]').text('#{t('merge_contacts.please_wait')}').addClass('disabled');", 
        complete: "jQuery('[data-verify-id=#{mail.id}]').text('#{escape_javascript(t('merge_contacts.activate_email'))}');",
        :html => {:id => "verify_email", 'data-verify-id' => mail.id}}</p>
      HTML
      output << %(<li>)
      output << content_tag(:span, "", :class => "email-tick #{!mail.primary_role ? "" : "primary"}")
      output << output2 if mail.primary_role
      output << content_tag(:p, h(mail.email), class: (mail.verified ? "" : "helper")) if !mail.primary_role
      output << output3 if !@user.deleted? and !@user.blocked? and !mail.verified and !mail.primary_role
      output << %(</li>)
    end
    output << %(</ul>)
    field_label = current_account.freshid_org_v2_enabled? ? I18n.t("js_translations.secondary_emails") : field.label
    head = content_tag(:p, field_label, :class => 'field-label break-word')
    output.join("").html_safe
    li = content_tag(:li, (head+output.join("").html_safe), :class => 'show-field')
  end

  def api_permitted_data
    {
      :only    => [:id,:name,:email,:created_at,:updated_at,:active,:job_title,
                 :phone,:mobile,:twitter_id, :description,:time_zone,:deleted, :helpdesk_agent,
                 :fb_profile_id,:external_id,:language,:address,:customer_id, :unique_external_id,
                 :head_id, :prime_user_id],
      :methods => [:custom_field,:head_name,:prime_user_name]
    }
  end
  
  def group_names 
    @user.requester_groups.pluck(:name).join(', ')
  end

end
