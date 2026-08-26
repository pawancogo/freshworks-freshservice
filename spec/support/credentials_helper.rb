# frozen_string_literal: true

module CredentialsHelper

  def credential_pattern(output = {})
    expected_output = output.deep_symbolize_keys
    result = {
      credential: {
        id: expected_output[:credential][:id],
        created_at: expected_output[:credential][:created_at],
        updated_at: expected_output[:credential][:updated_at],
        name: expected_output[:credential][:name],
        credential_type_id: expected_output[:credential][:credential_type_id],
        credential_type_value: expected_output[:credential][:credential_type_value],
        credential_data: expected_output[:credential][:credential_data],
        last_updated_user: expected_output[:credential][:last_updated_user],
        active: expected_output[:credential][:active]
      },
      mkp_data: expected_output[:credential][:mkp_data] || {}
    }
    result[:credential][:workspace_id] = expected_output[:credential][:workspace_id]
    return result
  end

  def create_test_credentials(options)
    test_creds = Account.current.itil_credentials.new.tap do |credential|
      credential.name = options[:name]
      credential.credential_type = options[:credential_type]
      credential.credential_data = options[:credential_data].deep_stringify_keys!
      credential.last_updated_by = Account.current.users.first.id
      credential.oauth_token = options[:oauth_token] if options[:oauth_token].present?
      credential.active = 1
      credential.save
    end
    test_creds
  end

  def credential_list_pattern(output = {})
    expected_output = output.deep_symbolize_keys
    result = {
      credentials: [{
        id: expected_output[:credential][:id],
        created_at: expected_output[:credential][:created_at],
        updated_at: expected_output[:credential][:updated_at],
        name: expected_output[:credential][:name],
        active: expected_output[:credential][:active],
        credential_type_id: expected_output[:credential][:credential_type_id]
      }]
    }
    return result
  end

  def get_auth_url_pattern(output = {})
    expected_output = output.deep_symbolize_keys
    {
      redirect_url: expected_output[:redirect_url],
      preview_code: expected_output[:preview_code],
      status_code: expected_output[:status_code],
      type: expected_output[:type]
    }
  end

  def invalid_grant_pattern(output = {})
    expected_output = output.deep_symbolize_keys
    {
      status_code: expected_output[:status_code],
      success: expected_output[:success]
    }
  end

  def grant_pattern(output = {})
    expected_output = output.deep_symbolize_keys
    {
      status_code: expected_output[:status_code],
      status: expected_output[:status]
    }
  end

  def invalid_client_cred_pattern(output = {})
    expected_output = output.deep_symbolize_keys
    {
      status_code: expected_output[:status_code],
      success: expected_output[:success],
      data: expected_output[:data],
      type: expected_output[:type]
    }
  end

  def valid_client_cred_pattern(output = {})
    expected_output = output.deep_symbolize_keys
    {
      status_code: expected_output[:status_code],
      data: expected_output[:data],
      type: expected_output[:type]
    }
  end

  def oauth_client_error(output = {})
    expected_output = output.deep_symbolize_keys
    {
      description: expected_output[:description],
      errors: [
        {
          field: expected_output[:errors][0][:field],
          message: expected_output[:errors][0][:message],
          code: expected_output[:errors][0][:code]
        }
      ]
    }
  end
end
