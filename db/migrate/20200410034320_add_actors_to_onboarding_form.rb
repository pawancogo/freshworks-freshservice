class AddActorsToOnboardingForm < ActiveRecord::Migration[5.2]
  shard :none
  ACTORS = [
    [ :hr, "js_translations.employee_onboarding.actors.hr", 1],
    [ :reporting_manager , "js_translations.employee_onboarding.actors.reporting_manager", 2],
    [ :employee, "js_translations.employee_onboarding.actors.employee", 3]
  ].freeze

  TRANSLATED_ACTORS_BY_TOKEN = ACTORS.map{|i| [i[0],i[1]]}.to_h # manual defining constants because the existing files will be changed to new data
  FIELD_HASH = {'reporting_manager': "actor_2", 'employee_email_address': "actor_3"}.freeze
  FIELD_NAME_ACTOR_MAPPING = {'reporting_manager': 2, 'employee_email_address': 3}.freeze

  SECTION_FIELD_ACTOR_VALUES = { 2 => {label: 'Reporting Manager Form'}, 3 => {label: 'Employee Form'}}.freeze

  FIELD_LABEL_BY_NAME = { "employee_email_address": "Employee Email Address", "reporting_manager": "Reporting Manager"}.freeze
  FIELD_PLACEHOLDER_BY_NAME = { "employee_email_address": "Enter employee email id",  "reporting_manager": "Enter reporting manager name"}.freeze
  
  ACTOR_HASH = {actors: [
    {"id": 1, "name": I18n.t(TRANSLATED_ACTORS_BY_TOKEN[:hr]), "active": true, "internal": true}, 
    {"id": 2, "name": I18n.t(TRANSLATED_ACTORS_BY_TOKEN[:reporting_manager]),  "active": true, "internal": true,"visible_initiator_fields": [], "email_type": 901}, 
    {"id": 3, "name": I18n.t(TRANSLATED_ACTORS_BY_TOKEN[:employee]),  "active": true, "internal": false, "visible_initiator_fields": [], "email_type": 902}
    ]}.freeze

  def self.up
    Sharding.execute_on_all_shards do 
      AccountIterator.each(joins:[:subscription]) do |account| 
          next unless (ob_form = account.employee_onboarding_form)
              next if ob_form.form_data.key?(:approvals)
              account.clear_onboarding_actors_from_cache if ob_form.form_data.key?(:actors)    
              #getting the mandatory actors_ids from items and forms
              active_actor_ids = []
              ob_form.form_data[:fields].each {|key, value| active_actor_ids << key.split('.').first.to_i}
              active_actor_ids =  ob_form.form_data[:items].collect {|key, value| key unless value.empty?}.compact | active_actor_ids.uniq!
              deletable_actor_ids = [1,2,3] - active_actor_ids
              
              total_fields = ob_form.fields.as_json #get hit

              #field_class population  # hr name update 
              total_fields.each do |f| 
                f['field_class'] = 'employee_onboarding_form'
                if f['name'] == 'actor_1'
                  f['label'] = ACTOR_HASH[:actors].first[:name]
                elsif deletable_actor_ids.any? and deletable_actor_ids.include?(f['name'].gsub('actor_','').to_i) #section field delete
                  total_fields.delete(f)
                end
              end 
              
              # initiator_fields made to custom if the actor is deletable and department migration added
              total_fields.find {|f| f['name'] =='actor_1'}['fields'].each do |f| 
                 if FIELD_HASH.keys.include?(f['name'].to_sym) and !deletable_actor_ids.include?(FIELD_NAME_ACTOR_MAPPING[f['name'].to_sym])
                     f['label'] = I18n.t("js_translations.employee_onboarding.default_fields.#{f['name']}")
                     f['field_options']['internal'] = (f['name'] == 'reporting_manager') ? 'true' : 'false'
                     f['name'] = FIELD_HASH[f['name'].to_sym]
                 elsif deletable_actor_ids.include?(FIELD_NAME_ACTOR_MAPPING[f['name'].to_sym])
                    f['custom'] = true
                 elsif f['name'] == 'department_name'
                     f['custom'] = true
                 end
              end

              # bulk update the changes
              ob_form.bulk_update_fields({fields: total_fields})
             
               if ob_form.errors.messages.any?
                  p "account_id: #{account.id} => #{ob_form.errors.messages}"
               else    
                  temp_hash = ACTOR_HASH.dup
                  temp_hash[:actors].each {|actor| actor[:active] = false if deletable_actor_ids.include?(actor[:id])}
                  ob_form.form_data.merge!(temp_hash)
                  ob_form.update_columns(form_data: ob_form.form_data)
               end   
      end 
    end 
  end  

  def self.down 
    Sharding.execute_on_all_shards do 
      AccountIterator.each(joins:[:subscription]) do |account| 
          next unless (ob_form = account.employee_onboarding_form)
              next unless ob_form.form_data.key?(:actors)
              missing_actor_ids = [1,2,3] - ob_form.active_actor_ids 
              total_fields = ob_form.fields.as_json
             
              # reverting field class  # reverting hr name updqte
              total_fields.each do |f| 
                f['field_class'] = ''
                if f['name'] == 'actor_1'
                  f['label'] = 'HR Form'
                end
              end

              # reverting section field delete
              missing_actor_ids.each {|id| total_fields << eob_build_field({label: SECTION_FIELD_ACTOR_VALUES[id][:label], name: "actor_#{id}"}) } if missing_actor_ids.any?

              revert_hash = FIELD_HASH.dup.invert
              
              # initiator fields reverting and department field revert
              total_fields.find {|f| f['name'] =='actor_1'}['fields'].each do |f|
                 if revert_hash.keys.include?(f['name'])
                     f['label'] = FIELD_LABEL_BY_NAME[revert_hash[f['name']]]
                     f['name'] = revert_hash[f['name']].to_s
                     f['field_options'].except!('internal')
                 elsif ['department_name', 'reporting_manager','employee_email_address'].include?(f['name'])
                     f['custom'] = false 
                 end
              end

            # bulk update the changes
            ob_form.bulk_update_fields({fields: total_fields})

            if ob_form.errors.messages.any?
               p "account_id: #{account.id} => #{ob_form.errors.messages}"
            else    
              ob_form.form_data = ob_form.form_data.except(:actors)
              ob_form.update_columns(form_data: ob_form.form_data)
            end
         end 
        end 
      end

          def self.eob_build_field(options) # here default values are populated as nil. Please check with the formserv end when you are specifying default value other then nil
           {
              label: options.fetch(:label),
              column_name: options.fetch(:name, nil), # added default field names
              name: options.fetch(:name),
              placeholder: options.fetch(:placeholder, nil),
              type:  options.fetch(:type, ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_section]),
              default: options.fetch(:default, true),
              required: options.fetch(:required, true),
              position: options.fetch(:position, nil),
              field_options: options.fetch(:field_options, {}),
              field_class: options.fetch(:field_class , ""),
              fields: [],
              action: options.fetch(:action, 'create'),
              id: options.fetch(:id, nil),
              link: options.fetch(:link, nil),
              parent_id: options.fetch(:parent_id, nil)
           }
          end
end
