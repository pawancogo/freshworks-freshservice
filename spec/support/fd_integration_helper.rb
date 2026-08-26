# frozen_string_literal: true

module FdIntegrationHelper
  SERVICE_CONFIGS = Psych.load_file("#{Rails.root}/config/service_configs.yml")[Rails.env].deep_symbolize_keys!
  FIELD_MAPPING_RESP = {"product_integration"=>{"id"=>123, "destination_product"=>"FRESHSERVICE", "destination_product_domain"=>"https://bookupshow.freshservice.com", "status"=>"ACTIVE", "mapping"=>[{"entity_name"=>"ticket", "field_mapping"=>[{"source_field"=>"subject", "destination_field"=>"subject", "source_field_type"=>"default_subject", "destination_field_type"=>"default_subject", "sync_direction"=>0}, {"source_field"=>"priority", "destination_field"=>"priority", "source_field_type"=>"default_priority", "destination_field_type"=>"default_priority", "sync_direction"=>1}, {"source_field"=>"status", "destination_field"=>"status", "source_field_type"=>"default_status", "destination_field_type"=>"default_status", "sync_direction"=>2, "choices_map"=>[{"value"=>[1, 3], "name"=>["Being Processed", "Open"]}, {"value"=>[4, 4], "name"=>["Resolved", "Resolved"]}]}, {"source_field"=>"impact", "destination_field"=>"impact", "source_field_type"=>"default_impact", "destination_field_type"=>"default_impact", "sync_direction"=>0, "choices_map"=>[{"value"=>[1, 3], "name"=>["Low", "Low"]}, {"value"=>[4, 4], "name"=>["Medium", "Medium"]}]}]}], "settings"=>{"is_sync_enabled"=>true}}}

  def desk_token
    SERVICE_CONFIGS[:service_configs][:freshdesk]
  end

  def jwt_token(domain = Account.current.full_domain)
    JWT.encode({iss: :freshdesk, domain: domain, exp: 2.days.from_now.to_i, iat: Time.now.to_i}, desk_token)
  end

  def auth_token(domain = Account.current.full_domain)
    "Token #{jwt_token(domain)}"
  end

  def ticket_pattern(output = {})
    expected_output = output.deep_symbolize_keys
    {
      ticket: {
        id: expected_output[:ticket][:id],
        status: expected_output[:ticket][:status],
        requester: expected_output[:ticket][:requester],
        group: expected_output[:ticket][:group],
        agent: expected_output[:ticket][:agent],
        priority: expected_output[:ticket][:priority],
        source: expected_output[:ticket][:source],
        urgency: expected_output[:ticket][:urgency],
        impact: expected_output[:ticket][:impact],
        department: expected_output[:ticket][:department],
        due_by: expected_output[:ticket][:due_by],
        fd_ticket_id: expected_output[:ticket][:fd_ticket_id],
        created_at: expected_output[:ticket][:created_at],
        updated_at: expected_output[:ticket][:updated_at],
        ticket_type: expected_output[:ticket][:ticket_type],
        subject: expected_output[:ticket][:subject],
        description: expected_output[:ticket][:description],
        category: expected_output[:ticket][:category],
        sub_category: expected_output[:ticket][:sub_category],
        item_category: expected_output[:ticket][:item_category],
        attachments: expected_output[:ticket][:attachments],
        description_html: expected_output[:ticket][:description_html],
        requester_id: expected_output[:ticket][:requester_id],
        requester_email: expected_output[:ticket][:requester_email],
        meta: {
          field_info: expected_output[:ticket][:meta][:field_info].each do |exp_resp|
            {
              name: exp_resp[:name],
              label: exp_resp[:label]
            }
          end
        }
      }
    }
  end

  def conversation_pattern(output = {})
    expected_output = output.deep_symbolize_keys
    {
      ticket_conversation: {
        id: expected_output[:ticket_conversation][:id],
        body: expected_output[:ticket_conversation][:body],
        body_html: expected_output[:ticket_conversation][:body_html],
        incoming: expected_output[:ticket_conversation][:incoming],
        private: expected_output[:ticket_conversation][:private],
        created_at: expected_output[:ticket_conversation][:created_at],
        updated_at: expected_output[:ticket_conversation][:updated_at],
        cc_emails: expected_output[:ticket_conversation][:cc_emails],
        from_email: expected_output[:ticket_conversation][:from_email],
        to_emails: expected_output[:ticket_conversation][:to_emails],
        bcc_emails: expected_output[:ticket_conversation][:bcc_emails],
        user_name: expected_output[:ticket_conversation][:user_name],
        user_id: expected_output[:ticket_conversation][:user_id],
        source: expected_output[:ticket_conversation][:source],
        attachments: expected_output[:ticket_conversation][:attachments]
      }
    }
  end

  def fd_tkt_summary(data = {}, params)
    output = data.deep_symbolize_keys
    {
      freshdesk_ticket: {
        id: output[:freshdesk_ticket][:id],
        subject: output[:freshdesk_ticket][:subject],
        agent: output[:freshdesk_ticket][:agent],
        agent_key: output[:freshdesk_ticket][:agent_key],
        status_key: output[:freshdesk_ticket][:status_key],
        status: output[:freshdesk_ticket][:status],
        due_by_key: output[:freshdesk_ticket][:due_by_key],
        due_by: output[:freshdesk_ticket][:due_by]
      }
    }
  end

  def ember_fd_tkt_summary(data = {}, params)
    output = data.deep_symbolize_keys
    {
      freshdesk_ticket: {
        id: output[:freshdesk_ticket][:id],
        subject: output[:freshdesk_ticket][:subject],
        agent: output[:freshdesk_ticket][:agent],
        description: output[:freshdesk_ticket][:description],
        requester: output[:freshdesk_ticket][:requester],
        meta: output[:freshdesk_ticket][:meta],
        resolved_properties: output[:freshdesk_ticket][:resolved_properties],
        attachments: output[:freshdesk_ticket][:attachments],
        due_by: output[:freshdesk_ticket][:due_by],
        created_at: output[:freshdesk_ticket][:created_at],
        ticket: params[:id],
        conv_visibility: 'ALL'
      }
    }
  end

  def fd_tkt_conversation_requester(requester)
    {
      active: requester[:active],
      email: requester[:email],
      job_title: requester[:job_title],
      language: requester[:language],
      mobile: requester[:mobile],
      name: requester[:name],
      phone: requester[:phone],
      time_zone: requester[:time_zone],
      avatar: requester[:avatar],
      id: requester[:id]
    }
  end

  def fd_tkt_conversation_summary(data = {})
    output = data.deep_symbolize_keys[:freshdesk_ticket_conversations]
    res_payload = [{
      id: output[:id],
      requester: fd_tkt_conversation_requester(output[:requester]),
      body: output[:body],
      updated_at: output[:updated_at],
      attachments: output[:attachments],
      private: output[:private],
      source: output[:source],
      ticket_id: output[:ticket_id]
    }]
    { freshdesk_ticket_conversations: res_payload }
  end

  def requested_items_pattern(output = {})
    expected_output = output.deep_symbolize_keys
    {
      requested_items:{
        items: expected_output.dig(:requested_items, :items).map do |exp_res|
          {
            name: exp_res[:name],
            price: exp_res[:price],
            description: exp_res[:description],
            icon_url: exp_res[:icon_url],
            stage_name: exp_res[:stage_name],
            quantity: exp_res[:quantity]
          }
        end
      }
    }
  end

  def field_mapping_pattern(output = {})
    expected_output = output.deep_symbolize_keys
    {
      field_mapping: expected_output[:field_mapping],
      meta: {
        fd_ticket_fields: expected_output[:meta][:fd_ticket_fields],
        fs_ticket_fields: expected_output[:meta][:fs_ticket_fields]
      }
    }
  end

  def link_response_pattern(output = {})
    expected_output = output.deep_symbolize_keys
    {
      account_id: expected_output[:account_id],
      success: expected_output[:success],
      status_code: expected_output[:status_code]
    }
  end

  def ticket_params_hash_with_fd
    cc_emails = [Faker::Internet.email, Faker::Internet.email]
    subject = Faker::Lorem.words(number: 10).join(' ')
    description = Faker::Lorem.paragraph
    email = Faker::Internet.email
    tags = [Faker::Name.name, Faker::Name.name]

    params_hash = { email: email, cc_emails: cc_emails, description: description, subject: subject,
                    priority: 2, status: 3, type: 'Incident', responder_id: @agent.id, source: 1, tags: tags,
                    due_by: 14.days.since.iso8601, fr_due_by: 1.days.since.iso8601, fd_ticket_id: Random.rand(999)
                  }
    params_hash
  end

  def create_ticket_with_fd(params = {}, group = nil)
    requester_id = params[:requester_id] #|| User.find_by_email("rachel@freshdesk.com").id
    unless requester_id
      user = add_new_user(@account)
      requester_id = user.id
    end
    account_id =  @account.id
    cc_emails = params[:cc_emails] || []
    subject = params[:subject] || Faker::Lorem.words(number: 10).join(" ")
    test_ticket = FactoryBot.build(:ticket, status: params[:status] || 2,
                                    display_id: params[:display_id],
                                    requester_id:  requester_id,
                                    subject: subject,
                                    responder_id: params[:responder_id],
                                    source: params[:source] || 2,
                                    cc_email: Helpdesk::Ticket.default_cc_hash.merge(cc_emails: cc_emails, reply_cc: cc_emails.dup, tkt_cc: cc_emails.dup),
                                    created_at: params[:created_at],
                                    account_id: account_id,
                                    ticket_type: params[:ticket_type] || "Incident",
                                    spam: params[:spam] || false,
                                    deleted: params[:deleted] || false,
                                    fd_ticket_id: params[:fd_ticket_id] || nil)
    test_ticket.build_ticket_body(description: params[:description] || Faker::Lorem.paragraph)
    if params[:fd_ticket_id].present?
      admin_agent = admin_agent = @account.all_users.joins(:user_roles).where('user_roles.role_id = 1').first
      application = Integrations::Application.install_or_update('freshdesk', @account.id, {api_token: admin_agent.single_access_token, fd_domain: @account.full_domain })
      test_ticket.integrated_resources.new(remote_integratable_id: params[:fd_ticket_id], installed_application_id: application.id)
    end
    test_ticket.save_ticket
    test_ticket
  end

  def set_conversation_visibility(visibility)
    config = Account.current.freshdesk_account.configs
    config[:inputs][:fd_conversation_visibility] = visibility
    Account.current.freshdesk_account.configs = config
    Account.current.freshdesk_account.save
  end

  def test_request_response
    desc = Faker::Lorem.paragraph
    { body: desc, body_text: desc, id: 31970095, incoming: false, private: true, user_id: 48013768120, support_email: nil, source: 2, category: 2, to_emails: ([]), from_email: nil, bcc_emails: nil, email_failure_count: nil, outgoing_failures: nil, thread_id: nil, thread_message_id: nil, created_at: '2021-08-17T09:49:38Z', updated_at: '2021-08-17T09:49:38Z', last_edited_at: '2021-09-15T04:41:13Z', last_edited_user_id: 48013768120, attachments: ([]), automation_id: nil, automation_type_id: nil, auto_response: false, ticket_id: 12, source_additional_info: nil, requester: ({ active: true, email: 'mat.rogers@freshdesk.com', job_title: 'freshworks', language: 'en', mobile: nil, name: 'Matt Rogers', phone: nil, time_zone: 'Chennai', avatar: nil, id: 48013768120 }) }.deep_stringify_keys
  end

  class Response
    attr_accessor :body, :status, :response_headers

    def initialize(body, status = 200)
      @body = body
      @status = status
      @response_headers = {}
    end
  end
end
