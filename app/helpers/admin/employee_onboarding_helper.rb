module Admin::EmployeeOnboardingHelper
  include OnboardingHelper
  include FormService::EmpOnboardingControllerMethods
    # Onboarding service item selection modal : item icon
    def view_icon(item, profile_size = :thumb, profile_class = "preview_pic", options = {})
      img_tag_options = { :onerror => "imgerror(this)", :alt => item.name }
      img_tag_options.update({:width => options.fetch(:width), :height => options.fetch(:height)}) if options.include?(:width)
      content_tag( :div, (item.icon && !item.icon.new_record? && !item.icon.marked_for_destruction? ? (image_tag item.icon.expiring_url(profile_size,7.days.to_i),
      img_tag_options) : "<span class='#{item.icon_name || 'default_services'}'/>".html_safe), :class => profile_class, :size_type => profile_size )
    end
    
    # Onboarding service item selection modal
    def new_service_item_modal_header
        html = "<div class='modal-header'>"
        html << "   <h3 class='ellipsis modal-title' title='#{t('js_translations.employee_onboarding.tabs_text.add_item')}'>"
        html << "       #{t('js_translations.employee_onboarding.tabs_text.add_item')}"
        html << "   </h3>"
        html << "   <input type='text' id='onboarding_catalog_search' autocomplete='off' placeholder='#{t('catalog.search.placeholder')}' data-search-url='#{fetch_catalog_admin_employee_onboarding_index_path}'/>"
        html << "</div>"
        html
    end
    
    def new_service_item_modal_body 
        html = "<div class='modal-body'>"
        html << "   <div class='loading-box'></div>"
        html << "</div>"
        html
    end
    
    def new_service_item_modal_footer 
        html = "<div class='modal-footer'></div>"
    end

    def get_requester_group_options(account) 
      Itil::RequesterGroup.get_requester_groups(account).collect {|i| [i[1],i[0]]}
    end

    def get_agent_group_options(account)
        account.groups_from_cache.collect {|f| [f.name,f.id]}
    end

    def success_response(response_code: :ok)
        render "/json_response", status: response_code
    end

    def error_response(response_code: :unprocessable_entity)
        render "/json_response", status: response_code
    end

    def requires_feature_for_catalog_items
      requires_feature(:service_catalog)
    end

    def validate_action_feature?
      params[:action].eql?('catalog_items')
    end

    def scoper
     current_account.employee_onboarding_form
    end

    def onboarding_request
       current_account.employee_onboardings
    end

    def data_will_change
        scoper.form_data_will_change!
    end

    def create_update_params
       Hash.new.tap do |actor_hash|
        ACTOR_INPUT_FIELDS.each do |elem|
          actor_hash[elem] = parse_params[elem]
        end
        actor_hash[:actor_id] = parse_params[:new_actor_id] || destroy_params[:actor_id]
       end
    end

    def destroy_params
      {actor_id: params[:id].to_i}
    end

    def form_update_params
     destroy_params.merge({fields: @form_params[:fields] })
    end

  def custom_sanitize_params(array_of_fields, sanitizer = RailsFullSanitizer)
    array_of_fields.each do |field|
      params[cname][field] = sanitizer.sanitize(params[cname][field]) if params.dig(cname, field)
    end
  end
end