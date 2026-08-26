module FormService::EmpOnboardingControllerMethods
    include FormService::ControllerMethods
    include Catalog::EmpOnboardingControllerMethods
    include FormService::EmpOnboardingConstants


    # Using the below, until the legacy methods of form are made available for sections as well. Pending on formserv end
    def active_fields(fields)
      fields.select { |f| f.deleted == false }.each do |section_field|
        if(section_field.has_section?)
          section_field.fields.delete_if { |field| field.deleted == true }
        end
      end
    end

    def get_other_actor_items actor_id
      actor_ids = get_other_actor_ids(actor_id)
      get_item_ids(actor_ids)
    end

    def get_other_actor_ids actor_id
      all_actors = current_account.employee_onboarding_form.active_actor_ids
      all_actors - [actor_id]
    end

    def get_item_ids(actor_ids = [])
      item_ids = if  @onboarding_request
                    @onboarding_request.actor_data.where(actor_id: actor_ids).inject([]) do |result, actor_data|
                      result << actor_data.item_data.keys.map(&:to_i)
                      result
                    end
                 else
                    scoper.form_data[:items].select { |k, _| actor_ids.include?(k) }.values.flatten
                 end
      item_ids.flatten! unless item_ids.blank?
      item_ids
    end

    def items_hash items_arr
      items_arr.inject([]) do |arr, item|
        arr << { id: item.id, name:item.name, icon_url: item.icon_url }
      end
    end

    def multi_lookup_field?
      type == ServiceForm::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_multi_lookup]
    end

    def multi_select_dropdown?
      type == ServiceForm::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_multi_select_dropdown]
    end

    def dropdown_field?
      type == ServiceForm::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown]
    end

    def dependent_field?
      type == ServiceForm::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dependent_dropdown]
    end

    def multi_select_field?
      multi_lookup_field? || multi_select_dropdown?
    end

    def choice_dependency_field?
      dropdown_field? || dependent_field? || multi_select_dropdown?
    end
    
end
