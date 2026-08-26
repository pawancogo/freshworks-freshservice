# frozen_string_literal: true

module Google::PeopleApi::ClientHelper
  include Google::PeopleApi::Constants

  def fetch_contact_group_create_request_body(group_name)
    {
      contactGroup: {
        name: group_name
      }
    }
  end

  def person_fields_valid?(person_fields)
    person_fields_arr = person_fields.nil? ? [] : person_fields.split(',')
    person_fields_arr.length.positive? && person_fields_arr.all? { |field| ALLOWED_PERSON_FIELDS.include? field }
  end

  def fetch_people_connections_url(query_params)
    url = "#{PEOPLE_CONNECTIONS_URL}?sources=#{CONTACT_SOURCE}&personFields=#{CGI.escape(query_params[:contact_fields])}"
    url += "&pageSize=#{query_params[:page_size]}" if query_params[:page_size].present?
    url += "&pageToken=#{query_params[:page_token]}" if query_params[:page_token].present?
    url += "&requestSyncToken=#{query_params[:request_sync_token]}" if query_params[:request_sync_token].present?
    url += "&syncToken=#{query_params[:sync_token]}" if query_params[:sync_token].present?
    url
  end

  def fetch_update_contact_url(contact_resource_name)
    endpoint = format(CONTACT_UPDATE_URL, contact_resource_name: contact_resource_name)
    "#{endpoint}?sources=#{CONTACT_SOURCE}&updatePersonFields=#{CGI.escape(UPDATE_PERSON_FIELDS)}&personFields=#{CGI.escape(PERSON_FIELDS)}"
  end

  def fetch_contact_batch_delete_request_body(contact_resource_names)
    {
      resourceNames: contact_resource_names
    }
  end

  def fetch_contact_batch_create_request_body(contact_objects)
    request = {
      contacts: [],
      readMask: 'names',
      sources: CONTACT_SOURCE
    }
    contact_objects.each do |contact_object|
      request[:contacts] << { contactPerson: contact_object }
    end
    request
  end

  def fetch_contact_batch_update_request_body(contact_objects)
    {
      contacts: contact_objects,
      updateMask: PERSON_FIELDS,
      readMask: 'names',
      sources: CONTACT_SOURCE
    }
  end

  def fetch_base_headers(token)
    {
      'Authorization': "Bearer #{token}",
      'Accept': 'application/json',
      'Content-Type': 'application/json'
    }
  end
end
