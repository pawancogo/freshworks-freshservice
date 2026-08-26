class Portal::Tags::Snippet < Liquid::Tag  

  # Snippets will work only if its value is present in the below hash
  RESTRICTED_FILE_HASH = {  
                            :new_ticket_form => "/support/tickets/request_form",
                            :new_topic_form    => "/support/discussions/topics/form", 
                            :signup_form  => "/support/signups/form",
                            :login_form   => "/support/login/form",
                            :forgot_password_form => "/support/login/forgot_password",                             
                            :search_form  => "/support/search",
                            :search_form_new => "/support/search_new",
                            # Partials that work only in topic details page
                            :topic_reply  => "/support/discussions/topics/reply_to_post",
                            :topic_vote   => "/support/discussions/topics/topic_vote",
                            # Partials that work only in ticket details and list page
                            # Should not be exposed in documentation
                            :reset_password_form => "/password_resets/form",
                            :activation_form => "/activations/form",
                            :ticket_add_people => "/support/tickets/add_people",
                            ticket_cc_sharer_people: "/support/tickets/cc_sharer_people",
                            :ticket_reply => "/support/tickets/reply",
                            :ticket_survey => "/support/tickets/ticket_survey",
                            :ticket_details => "/support/tickets/ticket_details",
                            :ticket_edit => "/support/tickets/ticket_edit",
                            :ticket_list => "/support/tickets/ticket_list",
                            :ticket_filters => "/support/tickets/filters",
                            :service_catalog => "/support/catalog/categories",
                            :related_articles_list => "/solution/shared/related_articles_list",
                            approval_details: "/support/tickets/approval_details",
                            ticket_export: "/support/tickets/ticket_export",
                            
                            :requested_items => "/support/catalog/items/requested_items",
                            :catalog_item_show => "/support/catalog/items/show",
                            :catalog_items_index => "/support/catalog/items/index",
                            :new_chat_form => "/bomgar/bomgar_chat",
                            :ticket_desc_contents => "/support/tickets/service_request_contents",
                            :notifications => "/support/notifications",
                            :approval_list => "/support/approvals/approval_list",
                            :agent_login_form   => "/support/login/agent_login",
                            :login_form_new   => "/support/login/form_without_agent_login",

                            employee_onboarding_tickets_page_title: "/support/employee_onboarding/onboarding_tickets_page_title",
                            employee_onboarding_tickets_page: "/support/employee_onboarding/onboarding_tickets_page",
                            employee_onboarding_tickets_list: "/support/employee_onboarding/ticket_list",
                            :employee_onboarding_new => "/support/employee_onboarding/new",
                            :onboarding_request_summary => "/support/employee_onboarding/request_summary",
                            :employee_onboarding_view => "/support/employee_onboarding/show",
                            :view_onb_requested_items => "/support/employee_onboarding/view_requested_items",

                            offboarding_tickets_page_title: "/support/offboarding/offboarding_tickets_page_title",
                            offboarding_tickets_page: "/support/offboarding/offboarding_tickets_page",
                            offboarding_tickets_list: "/support/offboarding/ticket_list",
                            offboarding_new: "/support/offboarding/new",
                            offboarding_view: "/support/offboarding/show",

                            :change_list => "/support/changes/change_list",
                            :change_details_conversations => "/support/changes/change_details_conversations",
                            :change_properties => "/support/changes/change_properties",
                            :change_filters => "/support/changes/filters",
                            change_add_people: "/support/changes/add_people",
                            :new_change_form => "/support/changes/new_change_form"
                           }

  def initialize(tag_name, markup, tokens)
    super
    @name = markup
    @name.strip!
  end

  def render(context)
    _file_path = file_path @name    
    render_erb(context, _file_path, :registers => context.registers) unless(_file_path.blank?)
  end

  def render_erb(context, file_name, locals = {})
    context.registers[:controller].send(:render_to_string, :partial => file_name, :locals => locals, :formats => :html)
  end

  def file_path file_name
    RESTRICTED_FILE_HASH[file_name.to_sym]
  end

end
