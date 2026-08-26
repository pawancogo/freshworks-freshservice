# frozen_string_literal: true

class Google::PeopleApi::Client
  include Google::PeopleApi::Constants
  include Google::PeopleApi::ClientHelper

  def initialize(google_account, access_token)
    @google_account = google_account
    @access_token = access_token
  end

  def fetch_all_contact_groups
    contact_group_object = RestClient::Request.execute(
      method: :get,
      url: CONTACT_GROUPS_BASE_URL,
      headers: fetch_base_headers(@access_token)
    )
    parsed_contact_group_object = JSON.parse(contact_group_object)
    parsed_contact_group_object
  rescue StandardError => e
    Rails.logger.info "Error occurred in fetch all contact groups API : #{e}"
    nil
  end

  def create_contact_group(group_name)
    contact_group_object = RestClient::Request.execute(
      method: :post,
      url: CONTACT_GROUPS_BASE_URL,
      payload: fetch_contact_group_create_request_body(group_name).to_json,
      headers: fetch_base_headers(@access_token)
    )
    contact_group_response_body = JSON.parse(contact_group_object)
    contact_group_response_body['resourceName']
  rescue StandardError => e
    Rails.logger.info "Error occurred in create contact groups API : #{e}"
    nil
  end

  def fetch_user_connections(query_params)
    return nil unless person_fields_valid?(query_params[:contact_fields])

    response = RestClient::Request.execute(
      method: :get,
      url: fetch_people_connections_url(query_params),
      headers: fetch_base_headers(@access_token)
    )
    connections_response = JSON.parse(response)
    connections_response
  rescue StandardError => e
    Rails.logger.info "Error occurred in fetch people connections : #{e}"
    nil
  end

  def create_contact(contact)
    response = RestClient::Request.execute(
      method: :post,
      url: "#{CONTACT_CREATE_URL}?sources=#{CONTACT_SOURCE}",
      payload: contact.to_json,
      headers: fetch_base_headers(@access_token)
    )
    person_response_object = JSON.parse(response)
    person_response_object
  rescue StandardError => e
    Rails.logger.info "Error occurred in contact create : #{e}"
    nil
  end

  def batch_create_contact(contact_objects)
    response = RestClient::Request.execute(
      method: :post,
      url: CONTACT_BATCH_CREATE_URL,
      payload: fetch_contact_batch_create_request_body(contact_objects).to_json,
      headers: fetch_base_headers(@access_token)
    )
    parsed_response = JSON.parse(response)
    parsed_response
  rescue RestClient::TooManyRequests => e
    Rails.logger.info "BatchCreateContact failed due to too many requests : #{e.inspect}"
    raise e
  rescue StandardError => e
    Rails.logger.info "Error occurred in batch contact create : #{e}"
    nil
  end

  def update_contact(contact_resource_name, contact_object)
    response = RestClient::Request.execute(
      method: :patch,
      url: fetch_update_contact_url(contact_resource_name),
      payload: contact_object.to_json,
      headers: fetch_base_headers(@access_token)
    )
    person_response = JSON.parse(response)
    person_response
  rescue RestClient::ResourceNotFound
    Rails.logger.info "Contact does not exist. Adding the contact #{contact_object.inspect}"
    person_response = create_contact(contact_object)
    person_response
  rescue StandardError => e
    Rails.logger.info "Error occurred in contact update : #{e}"
    nil
  end

  def batch_update_contact(contact_objects)
    response = RestClient::Request.execute(
      method: :post,
      url: CONTACT_BATCH_UPDATE_URL,
      payload: fetch_contact_batch_update_request_body(contact_objects).to_json,
      headers: fetch_base_headers(@access_token)
    )
    parsed_response = JSON.parse(response)
    parsed_response
  rescue StandardError => e
    Rails.logger.info "Error occurred in batch contact create : #{e}"
    nil
  end

  def delete_contact(contact_resource_name)
    url = format(CONTACT_DELETE_URL, contact_resource_name: contact_resource_name)
    RestClient::Request.execute(
      method: :delete,
      url: url,
      headers: fetch_base_headers(@access_token)
    )
    true
  rescue StandardError => e
    Rails.logger.info "Error occurred in contact delete : #{e}"
    nil
  end

  def batch_delete_contact(contact_resource_names)
    RestClient::Request.execute(
      method: :post,
      url: CONTACT_BATCH_DELETE_URL,
      payload: fetch_contact_batch_delete_request_body(contact_resource_names).to_json,
      headers: fetch_base_headers(@access_token)
    )
    true
  rescue StandardError => e
    Rails.logger.info "Error occurred in contact batch delete : #{e}"
    nil
  end
end
