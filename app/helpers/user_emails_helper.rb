module UserEmailsHelper
  class FreshdeskDomElement < CustomFields::View::DomElement

    def initialize(form_builder, object_name, class_name, field, field_label, dom_type, required, enabled,
                   field_value = '', dom_placeholder = '', bottom_note = '', args = {})
    @account = args[:account]
    @freshid_enabled = @account&.freshid_org_v2_enabled? ? true : false
    super
    end

    def construct_email
      construct_user_email
    end

    def construct_disabled
      if @field_name.eql?("email".freeze)
        @field_value = @account.freshid_org_v2_enabled? ? @form_builder.object.secondary_emails : @form_builder.object.emails.join(", ")
      end
      super
    end

    private

    def construct_user_email
      output = <<-HTML
        <div id="emails_con" class="email_con">
        <ul class="user_emails #{@freshid_enabled ? 'freshid-emails': ''}">
          #{display_user_emails}
        </ul>
        <div class="ue_add_email clear"><a id="add_new_mail" class="#{@form_builder.object.new_record? ? "disabled" : ""}" href="javascript:void(null);">
          <span class="add_pad ue_action_icons ficon-plus fsize-12"></span><span id="add_email"></span>#{t('merge_contacts.add_another')}</a></div>
        </div>
      HTML
      output.html_safe
    end

    def display_user_emails
      output = []
      count = @freshid_enabled ? 1 : 0
      @form_builder.fields_for :user_emails do |ue|
        next if !ue.object.new_record? && ue.object.primary_role && @account.freshid_org_v2_enabled?
        if @account.freshid_org_v2_enabled?
          ue.instance_variable_set(:@object_name, "user[user_emails_attributes][#{count}]")
        end
        output << %(<li class="#{ue.object.primary_role ? "disabled" : ""} #{ue.object.new_record? ? "new_email" : ""}" data-count = "#{count}" data-email = "#{html_escape ue.object.email}" data-id = "#{ue.object.id}">)
        if !ue.object.primary_role && ( !@account.freshid_org_v2_enabled? || @form_builder.object.secondary_emails.present? )
          output << content_tag(:span, "", :class => "remove_pad ue_remove_image ue_action_icons ficon-minus fsize-12", "data-email" => ue.object.id)
          title = t('merge_contacts.make_primary')
        else
          output << %(<span class='remove_pad ue_action_icons #{@freshid_enabled ? 'ue_cancel_email': 'ue_remove_image disabled'} ficon-minus fsize-12'></span>)
          title = t('merge_contacts.primary')
        end

        if ue.object.new_record?
            output << ue.text_field(:email, :id => "email_sec", :class => "useremail cont text ue_input #{!@freshid_enabled? 'fillone' : ''}", "autocomplete" => "off", "placeholder" => t('contacts.email_placeholder'), "data-verified" => ue.object.verified)
        else
            output << ue.hidden_field(:email, :id => "email_sec", :class => "useremail cont #{!@freshid_enabled && ue.object.primary_role? ? "disabled" : ""} text ue_input #{!@freshid_enabled? 'fillone' : ''}", "autocomplete" => "off", "data-verified" => ue.object.verified)
            output << "<p data-ellipsis=true class='ue_text #{!@freshid_enabled && ue.object.primary_role? ? "disabled" : ""}'>#{html_escape ue.object.email}</p>"
        end

        unless ue.object.new_record?
          if ue.object.verified?
            if !@freshid_enabled
            output << content_tag(:span, "", 
                        :class => "email-tick tooltip fsize-20 #{ue.object.primary_role ? "ficon-checkmark-round primary" : "make_primary"}",
                        :title => title)
            else
              output << link_to(I18n.t('js_translations.set_primary_mail'), 'javascript:void(null)', :class => 'set-primary-mail');
            end
          else
            output << content_tag(:span, "", 
                        :class => "email-tick tooltip ficon-checkmark-round fsize-20 primary disabled",
                        :title => title) if ue.object.primary_role && !@freshid_enabled
            output << content_tag(:span, "", class: "email-tick tooltip ficon-unverified unverified fsize-16", title: t('js_translations.not_verified'))
          end
        end
        output << ue.hidden_field(:id, :class => "ue_id")
        output << ue.hidden_field(:primary_role, :class => "ue_primary") 
        output << ue.hidden_field(:_destroy, :value => false, :class => "ue_destroy")
        # output << %(<label id="email_sec_#{ue.object.id}-error" class="error" for="email_sec_#{ue.object.id}"></label>)
        output << "</li>"
        count = count+1
      end
      output.join("").html_safe
    end

  end
end