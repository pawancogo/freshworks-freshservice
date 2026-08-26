# frozen_string_literal: true
module Support
  module OffboardingRequestHelper
    include Offboarding::Constants
    # actor_details_hash = {"1"=>{"value"=>1, "internal"=>true}, "2"=>{"value"=>2, "internal"=>true}, "3"=>{"value"=>"bhooshi2@gmail.com", "internal"=>false}}
    def get_actors_info
      populate_actor_values(actors_details_hash) if request_data.key?(:actors)
    end

    def get_actor_field_value(actor_id) # UI exposed method
      if request_data.key?(:actors)
        request_data[:actors].fetch("#{actor_id}", {}).try('[]', 'value')
      else  # handled for old data with new code
        case actor_id
          when INITIATOR
            initiator
          when ACTORS_BY_TOKEN[:reporting_manager]
            request_data[:reporting_manager].to_i
        end
      end
    end

    def check_internal?(actor_id) # UI exposed method
      internal_actor_ids.include?(actor_id)
    end

    def process_2nd_stakeholder_data(data, attachment_ids = nil, options = nil)
      data.each do |key, value|
        if key.eql?('common_fields') || attachment_ids
          process_attachment_ids(attachment_ids, value, options)
        else
          extract_data_and_process_attachments(value, attachment_ids, options)
        end
      end
    end

    def extract_data_and_process_attachments(value, attachment_ids, options)
      if value.is_a?(Hash) && (form_data = value['form_data']) # To access SW data
        process_attachment_ids(attachment_ids, form_data, options)
      else
        value.each do |fdata|
          next unless fdata.is_a?(Hash)
          form_data = fdata.values.first['form_data'] # To access Asset data
          process_attachment_ids(attachment_ids, form_data, options)
        end
      end
    end

    private

    def populate_actor_values(actor_details_hash)
      internal_user_ids = []
      actor_details_hash.each do |_actor_id, field_details|
        field_details['internal'] ? (internal_user_ids << field_details['value'].to_i) : (field_details[:email] = field_details['value'])
      end

      internal_id_value_hash = get_user_details(internal_user_ids) # query the value
      actor_details_hash.each_with_object({}) do |(actor_id, field_details), result_hash|
        result_hash[Integer(actor_id)] = field_details['internal'] ? field_details.merge!(internal_id_value_hash[field_details['value'].to_i]) : field_details
        result_hash
      end
    end

    def internal_actor_ids
      request_data.key?(:actors) ? (request_data[:actors].select { |_k, v| v['internal'] }.keys.map(&:to_i)) : PREV_ACTORS.keys - [ACTORS_BY_TOKEN[:employee]]
    end

    def get_user_details(internal_user_ids) # always give details with initiator in a single query
      result_hash = {}
      return result_hash if internal_user_ids.blank?
      users_info = account.all_users.where(id: internal_user_ids).select('id, email, name').group_by(&:id)
      users_info.keys.each { |user_id| result_hash[user_id] = {name: users_info[user_id].first.name, email: users_info[user_id].first.email} }
      result_hash
    end

    def process_attachment_ids(attachment_ids, form_data, options)
      attachment_ids ? attachment_ids.concat(collect_attachment_ids(form_data)) : transform_attachments(form_data, options)
    end
  end
end
