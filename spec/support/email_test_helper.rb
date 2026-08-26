# frozen_string_literal: true

module EmailTestHelper
  # endpoint: outbound specific params
  def valid_outbound_params
    {
      to: [Faker::Internet.email],
      from: Faker::Internet.email,
      subject: Faker::Lorem.characters(number: ApiConstants::MAX_LENGTH_STRING - 1 ),
      body: Faker::Lorem.characters(number: ApiConstants::MAX_LENGTH_TEXT - 1)
    }
  end

    # endpoint: outbound specific params
  def valid_outbound_params_with_user_id
    {
      to: [Faker::Internet.email],
      from: Faker::Internet.email,
      subject: Faker::Lorem.characters(number: ApiConstants::MAX_LENGTH_STRING - 1 ),
      body: Faker::Lorem.characters(number: ApiConstants::MAX_LENGTH_TEXT - 1),
      user_ids: [Faker::Number.number(digits: 1)]
    }
  end

  # endpoint: outbound specific params
  def valid_outbound_params_with_ws_id
    {
      to: [Faker::Internet.email],
      from: Faker::Internet.email,
      subject: Faker::Lorem.characters(number: ApiConstants::MAX_LENGTH_STRING - 1 ),
      body: Faker::Lorem.characters(number: ApiConstants::MAX_LENGTH_TEXT - 1),
      user_ids: [Faker::Number.number(digits: 1)],
      workspace_id: Workspace.primary_workspace_display_id
    }
  end

  # endpoint: outbound specific params
  def invalid_outbound_datatype_params
    {
      to: Faker::Internet.email,
      from: Faker::Lorem.words,
      cc: Faker::Lorem.characters(number: 10),
      bcc: Faker::Lorem.characters(number: 10),
      reply_to: Faker::Lorem.characters(number: 10),
      subject: Faker::Lorem.words,
      body: Faker::Lorem.words
    }
  end

  # all params for OutboundEmailValidation
  def invalid_datatype_params
    invalid_outbound_datatype_params.merge!({
      agent_notification: Faker::Lorem.words,
      placeholders: Faker::Lorem.words
    })
  end

  def invalid_email_params
    {
      from: Faker::Name.name,
      to: Faker::Lorem.words,
      cc: Faker::Lorem.words,
      bcc: Faker::Lorem.words,
      reply_to: Faker::Lorem.words
    }
  end

  def invalid_max_email_params
    {
      to: max_plus_email_count.times.collect { Faker::Internet.email },
      cc: max_plus_email_count.times.collect { Faker::Internet.email },
      bcc: max_plus_email_count.times.collect { Faker::Internet.email },
      reply_to: max_plus_email_count.times.collect { Faker::Internet.email }
    }
  end

  def max_plus_email_count
    @_max_plus_email_count ||= ::Ticket::ApiTicketConstants.max_email_count + 10
  end

  def invalid_field_params
    valid_outbound_params.merge!(agent_notification: Faker::Lorem.words)
  end

  def data_type_error(field:, expected:, given:)
    bad_request_error_pattern(field, :datatype_mismatch, code: :datatype_mismatch,
      expected_data_type: expected, prepend_msg: :input_received, given_data_type: given)
  end

  def invalid_email_error(field:, is_arr: true)
    msg = is_arr ? "It should contain elements that are in the 'valid email address' format" : "It should be in the 'valid email address' format"
    bad_request_error_pattern(field, msg, code: :invalid_value)
  end

  def assert_queue_size(expected_size)
    job = Sidekiq::Queues.jobs_by_queue['deliver_emails_trial']
    assert_equal job.size, expected_size
  end

  def max_plus_email_count_error(field:)
    { field: field, message: "Has #{max_plus_email_count} values, it can have maximum of #{::Ticket::ApiTicketConstants.max_email_count} values", code: 'invalid_value' }
  end

  def create_agent_with_manage_schedules_privilege
    role = create_role({ name: Faker::Name.name, privilege_list: %w[manage_schedules]})
    add_agent(@account, name: Faker::Name.name, active: 1, role_ids: [role.id], api_key_enabled: false)
  end

  def workspace_roles_params(workspace_id = 2)
    { "to_workspace_roles": [{ "workspace_id": workspace_id, "roles": %w[manage_schedules] }] }
  end

  def invalid_workspace_roles_params
    { "to_workspace_roles": [{ "workspace_id": -1, "roles": %w[manage_schedules] }] }
  end

  def valid_workspace_invalid_roles_params(workspace_id = 2)
    { "to_workspace_roles": [{ "workspace_id": workspace_id, "roles": [''] }] }
  end
end
