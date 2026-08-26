 # frozen_string_literal: true

 module Dashboard
   module Services
     class Journey
       def initialize(current_account:, current_user:)
         @current_account = current_account
         @current_user = current_user
       end

       def custom_journey_filters(only: nil)
         filter_name = :custom_journey_request_filters
         journey_request_filters = current_account.safe_send(filter_name)
           .my_journey_request_filters(current_user, :journey_request, current_account)
           .select { |f| f.data[:advanced_data_hash].nil? }
         return (only.blank? || only.eql?(:journey)) ? journey_request_filters : [] unless activity_list_and_dashboard_enabled?(false)

         activity_filter_name = :custom_journey_request_activity_filters
         journey_activity_filters = current_account.safe_send(activity_filter_name)
           .accessible_to_user(current_user)
           .order(created_at: :desc)
           .select { |f| f.data[:advanced_data_hash].nil? }

         handle_final_return_values(only, journey_request_filters, journey_activity_filters)
       end

       def default_journey_filters(only: nil)
         journey_request_filters = Journeys::Filter.default_views
         return (only.blank? || only.eql?(:journey)) ? journey_request_filters : [] unless activity_list_and_dashboard_enabled?(current_account.blank?)

         config = ListView::Configs::Journeys::JourneyRequestActivityConfig
         label_keys = config.const_defined?(:DEFAULT_FILTER_LABEL_KEYS) ? config::DEFAULT_FILTER_LABEL_KEYS : {}
         journey_activity_filters = config::VISIBLE_DEFAULT_FILTERS.map do |name|
           translation_key = label_keys[name.to_sym]
           {
             id: name,
             name: I18n.t(translation_key, default: name.to_s.humanize.titleize),
             default: true,
             sub_module_type: config::ENTITY_CONFIG[:model_class_name]
           }
         end

         handle_final_return_values(only, journey_request_filters, journey_activity_filters)
       end

       private

       attr_reader :current_account, :current_user

       def activity_list_and_dashboard_enabled?(current_account_blank)
         return true if current_account_blank
         current_account.esm_jnys_activity_list? && current_account.esm_jr_activity_dashboard?
       end

       def handle_final_return_values(only, journey_request_filters, journey_activity_filters)
         return journey_request_filters if only.eql?(:journey)
         return journey_activity_filters if only.eql?(:jny_activity)
         (journey_request_filters + journey_activity_filters).uniq
       end
     end
   end
 end
