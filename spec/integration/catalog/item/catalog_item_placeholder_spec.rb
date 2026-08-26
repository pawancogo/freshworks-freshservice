# frozen_string_literal: true

::RSpec.describe 'Catalog Item Email Notification Placeholders', type: :request do
  include ::Catalog::ItemHelper
  include ::AttachmentHelper

  before_all do
    @account = make_account_current
  end

  let(:admin_user) { User.find_by(email: 'sample@freshservice.com') }
  let(:agent_user) { create(:user_agent) }
  let(:rte_html_content) { '<p>This is <strong>bold</strong> and <em>italic</em> text with <a href="example.com">link</a></p>' }
  let(:rte_field_label) { "RTE Test Field #{Time.now.to_i}" }
  let(:headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'Authorization' => generate_authorization_header(agent_user)
    }
  end

  let(:category) { create_service_category }

  def place_service_request(catalog_item, custom_fields = {}, agent_user, headers)
    Sidekiq::Testing.inline! do
      post "/api/_/catalog/service-items/#{catalog_item.display_id}/place-request",
           params: {
             email: agent_user.email,
             custom_fields: custom_fields
           }.to_json,
           headers: headers
    end
    expect(response).to have_http_status(:ok)
    json = parsed_response
    service_request_id = json['service_request']['id']
    expect(service_request_id).to be_present
    service_request_id
  end

  describe 'POST /api/_/catalog/service-items/:catalog_item_id/place-request' do
    context 'Email notification with RTE, attachment and formula fields' do
      before_all do
        make_account_current
        workspace = Account.current.workspaces.first
        @notification = workspace.email_notifications.find_by(notification_type: EmailNotification::NEW_TICKET)
        @original_template = @notification.requester_template
        @notification.update!(
          requester_notification: true,
          requester_template: '<p>Your service request has been created.</p><p>Service Item Details:</p>{{ticket.service_item_fields}}'
        )
      end

      after(:all) do
        make_account_current
        @notification&.update!(requester_template: @original_template) if @original_template
      end

      before do
        make_account_current
        enable_feature(:rte_fields)
        enable_feature(:service_catalog)
        enable_feature(:formula_attachment_fields)
        enable_flag(:itsm_sr_new_fields)
        Account.current.enable_support_v2
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        @mock_smtp = MockSmtp.new
        allow_any_instance_of(Mail::Message).to receive(:delivery_method).and_return(@mock_smtp)
        allow(Helpdesk::TicketNotifier).to receive(:deliver_mail) do |arg|
          @mock_smtp.deliver!(arg)
        end
        allow(Mail).to receive(:delivery_method).and_return(@mock_smtp)
      end

      after do
        make_account_current
        disable_feature(:rte_fields)
        disable_feature(:service_catalog)
        disable_feature(:formula_attachment_fields)
        clear_flag(:itsm_sr_new_fields)
        Account.current.disable_support_v2
        @mock_smtp&.clear_mails
      end

      it 'Verify email notification handles RTE field with HTML tags', testID: %w(61793833 61793831 61793797 61793816 61791445 61791444 61791443) do
        make_account_current
        item = create_service_item_with_rte_field(category.id, label_value: rte_field_label)
        rich_text_field = item.flat_fields.find { |f| f.type_as_token == 'rich_text' }
        custom_fields = { "#{rich_text_field.api_name}": rte_html_content }
        service_request_id = place_service_request(item, custom_fields, agent_user, headers)
        make_account_current
        service_request = Account.current.tickets.find_by(display_id: service_request_id)
        expect(service_request).to be_present
        delivered_mails = @mock_smtp.delivered_mails
        expect(delivered_mails).not_to be_empty
        delivered_mail = delivered_mails.find { |mail| mail.to.include?(agent_user.email) }
        expect(delivered_mail).to be_present
        email_body = delivered_mail.html_part.body.encoded
        expect(email_body).to include('Service Item Details:')
        expect(email_body).to include('<strong>bold</strong>')
        expect(email_body).to include('<em>italic</em>')
        expect(email_body).to include('<a href="example.com" rel="noreferrer">link</a>'.encode)
      end

      # it 'Verify email notification includes RTE fields with large content (5 fields with max 1MB each)', testID: '61793826' do
      #   make_account_current
      #   item = create_service_item(category.id, visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published], workspace_id: Workspace.primary_workspace_display_id, applicable_to_workspace_ids: [Workspace.primary_workspace_display_id])
      #   rte_field_labels = Array.new(5) { |i| "RTE Large Field #{i + 1} #{Time.now.to_i}" }
      #   item.fields = rte_field_labels.map do |label|
      #     get_field({ type: :custom_rich_text, label: label })
      #   end
      #   item.save!
      #   large_content_base = '<p>This is <strong>bold</strong> and <em>italic</em> text with <a href="example.com">link</a>. ' \
      #                        'Lorem ipsum dolor sit amet, consectetur adipiscing elit. Sed do eiusmod tempor incididunt ut labore et dolore magna aliqua.</p>'
      #   repeat_count = (1024 * 1024) / large_content_base.bytesize
      #   large_rte_content = large_content_base * repeat_count
      #   rte_fields = item.flat_fields.select { |f| f.type_as_token == 'rich_text' }
      #   expect(rte_fields.size).to eq(5)
      #   custom_fields = rte_fields.each_with_object({}) do |field, hash|
      #     hash[field.api_name.to_sym] = large_rte_content
      #   end
      #   service_request_id = place_service_request(item, custom_fields, agent_user, headers)
      #   make_account_current
      #   service_request = Account.current.tickets.find_by(display_id: service_request_id)
      #   expect(service_request).to be_present
      #   delivered_mails = @mock_smtp.delivered_mails
      #   expect(delivered_mails).not_to be_empty
      #   delivered_mail = delivered_mails.find { |mail| mail.to.include?(agent_user.email) }
      #   expect(delivered_mail).to be_present
      #   email_body = delivered_mail.html_part.body.encoded
      #   expect(email_body).to include('Service Item Details:')
      #   rte_field_labels.each do |label|
      #     expect(email_body).to include(label)
      #   end
      #   expect(email_body).to include('<strong>bold</strong>')
      #   expect(email_body).to include('<em>italic</em>')
      # end

      it 'Verify email notification handles attachment field with encrypted files', testID: %w(61793834 61793832 61793827 61793798 61791445 61791444 61791443) do
        make_account_current
        attachment_label = "Encrypted Attachment Field #{Time.now.to_i}"
        item = create_service_item_with_attachment_field(category.id, label_value: attachment_label, max_attachment_limit: 3)
        attachment_field = item.flat_fields.find { |f| f.type_as_token == 'attachment' }
        att = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        att_same_file = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        att_large_file = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        att_large_file.update!(content_file_size: 20 * 1024 * 1024)
        custom_fields = { "#{attachment_field.api_name}": [att.id, att_same_file.id, att_large_file.id] }
        service_request_id = place_service_request(item, custom_fields, agent_user, headers)
        make_account_current
        service_request = Account.current.tickets.find_by(display_id: service_request_id)
        expect(service_request).to be_present
        delivered_mails = @mock_smtp.delivered_mails
        expect(delivered_mails).not_to be_empty
        delivered_mail = delivered_mails.find { |mail| mail.to.include?(agent_user.email) }
        expect(delivered_mail).to be_present
        email_body = delivered_mail.html_part.body.encoded
        url_hash = {
            host: service_request.portal_host,
            protocol: service_request.url_protocol
          }
        url = Rails.application.routes.url_helpers.helpdesk_attachment_url(att, url_hash)
        expect(email_body).to include("<a href='#{url}'>#{att.content_file_name}</a>")
        url = Rails.application.routes.url_helpers.helpdesk_attachment_url(att_same_file, url_hash)
        expect(email_body).to include("<a href='#{url}'>#{att_same_file.content_file_name}</a>")
        url = Rails.application.routes.url_helpers.helpdesk_attachment_url(att_large_file, url_hash)
        expect(email_body).to include("<a href='#{url}'>#{att_large_file.content_file_name}</a>")
      end

      it 'Verify email notification handles formula field with text concatenation', testID: %w(61793835 61793799 61791445 61791444 61791443 61791427) do
        make_account_current
        formula_field_label = "Formula Concat Field #{Time.now.to_i}"
        item = create_service_item(category.id, visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published], workspace_id: Workspace.primary_workspace_display_id, applicable_to_workspace_ids: [Workspace.primary_workspace_display_id])
        text_field = get_field({ type: :custom_text, label: 'User Input Text' })
        item.fields = [text_field]
        item.save!
        item.reload
        created_text_field = item.flat_fields.first
        text_field_name_without_suffix = created_text_field.name.sub(/_\d+$/, '')
        formula_field = get_field({
          type: :custom_text,
          formula: true,
          label: formula_field_label,
          expression: "concat('Welcome: ', '{{#{text_field_name_without_suffix}}}', ' - Service: ', '{{name}}')"
        })
        existing_fields_as_json = item.fields.map(&:as_json)
        item.fields = existing_fields_as_json + [formula_field]
        item.save!
        item.reload
        text_field_obj = item.flat_fields.reject(&:formula_field?).first
        formula_field_obj = item.flat_fields.find(&:formula_field?)
        expect(formula_field_obj).to be_present
        user_input_value = 'John Doe'
        custom_fields = { "#{text_field_obj.api_name}": user_input_value }
        service_request_id = place_service_request(item, custom_fields, agent_user, headers)
        make_account_current
        service_request = Account.current.tickets.find_by(display_id: service_request_id)
        expect(service_request).to be_present
        delivered_mails = @mock_smtp.delivered_mails
        expect(delivered_mails).not_to be_empty
        delivered_mail = delivered_mails.find { |mail| mail.to.include?(agent_user.email) }
        expect(delivered_mail).to be_present
        email_body = delivered_mail.html_part.body.encoded
        expect(email_body).to include('Service Item Details:')
        expect(email_body).to include(formula_field_label)
        expect(email_body).to include('Welcome:')
        expect(email_body).to include(user_input_value)
        expect(email_body).to include(item.name)
      end
    end

    context 'Email notification with visible_service_item_fields placeholder' do
      before_all do
        make_account_current
        workspace = Account.current.workspaces.first
        @notification = workspace.email_notifications.find_by(notification_type: EmailNotification::NEW_TICKET)
        @original_template = @notification.requester_template
        @notification.update!(
          requester_notification: true,
          requester_template: '<p>Your service request has been created.</p><p>Service Item Details:</p>{{ticket.visible_service_item_fields}}'
        )
      end

      after(:all) do
        make_account_current
        @notification&.update!(requester_template: @original_template) if @original_template
      end

      before do
        make_account_current
        enable_feature(:rte_fields)
        enable_feature(:service_catalog)
        enable_feature(:formula_attachment_fields)
        enable_flag(:itsm_sr_new_fields)
        Account.current.enable_support_v2
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        @mock_smtp = MockSmtp.new
        allow_any_instance_of(Mail::Message).to receive(:delivery_method).and_return(@mock_smtp)
        allow(Helpdesk::TicketNotifier).to receive(:deliver_mail) do |arg|
          @mock_smtp.deliver!(arg)
        end
        allow(Mail).to receive(:delivery_method).and_return(@mock_smtp)
      end

      after do
        make_account_current
        disable_feature(:rte_fields)
        disable_feature(:service_catalog)
        disable_feature(:formula_attachment_fields)
        clear_flag(:itsm_sr_new_fields)
        Account.current.disable_support_v2
        @mock_smtp&.clear_mails
      end

      it 'Verify email notification handles RTE, attachment and formula fields using visible_service_item_fields placeholder', testID: %w(61793802 61793801 61793800 61791426) do
        make_account_current
        formula_field_label = "Formula Concat Field #{Time.now.to_i}"
        attachment_label = "Attachment Field #{Time.now.to_i}"
        item = create_service_item(category.id, visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published], workspace_id: Workspace.primary_workspace_display_id, applicable_to_workspace_ids: [Workspace.primary_workspace_display_id])
        rte_field = get_field({ type: :custom_rich_text, label: rte_field_label })
        text_field = get_field({ type: :custom_text, label: 'User Input Text' })
        attachment_field = get_field({ type: :custom_attachment, label: attachment_label, max_attachment_limit: 3 })
        item.fields = [rte_field, text_field, attachment_field]
        item.save!
        item.reload
        created_text_field = item.flat_fields.find { |f| f.type_as_token == 'text' }
        text_field_name_without_suffix = created_text_field.name.sub(/_\d+$/, '')
        formula_field = get_field({
          type: :custom_text,
          formula: true,
          label: formula_field_label,
          expression: "concat('Welcome: ', '{{#{text_field_name_without_suffix}}}', ' - Service: ', '{{name}}')"
        })
        existing_fields_as_json = item.fields.map(&:as_json)
        item.fields = existing_fields_as_json + [formula_field]
        item.save!
        item.reload
        rich_text_field_obj = item.flat_fields.find { |f| f.type_as_token == 'rich_text' }
        text_field_obj = item.flat_fields.find { |f| f.type_as_token == 'text' && !f.formula_field? }
        attachment_field_obj = item.flat_fields.find { |f| f.type_as_token == 'attachment' }
        formula_field_obj = item.flat_fields.find(&:formula_field?)
        expect(formula_field_obj).to be_present
        att = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        att_large_file = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        att_large_file.update!(content_file_size: 20 * 1024 * 1024)
        user_input_value = 'John Doe'
        custom_fields = {
          "#{rich_text_field_obj.api_name}": rte_html_content,
          "#{text_field_obj.api_name}": user_input_value,
          "#{attachment_field_obj.api_name}": [att.id, att_large_file.id]
        }
        service_request_id = place_service_request(item, custom_fields, agent_user, headers)
        make_account_current
        service_request = Account.current.tickets.find_by(display_id: service_request_id)
        expect(service_request).to be_present
        delivered_mails = @mock_smtp.delivered_mails
        expect(delivered_mails).not_to be_empty
        delivered_mail = delivered_mails.find { |mail| mail.to.include?(agent_user.email) }
        expect(delivered_mail).to be_present
        email_body = delivered_mail.html_part.body.encoded
        expect(email_body).to include('Service Item Details:')
        expect(email_body).to include('<strong>bold</strong>')
        expect(email_body).to include('<em>italic</em>')
        expect(email_body).to include('<a href="example.com" rel="noreferrer">link</a>'.encode)
        url_hash = {
          host: service_request.portal_host,
          protocol: service_request.url_protocol
        }
        url = Rails.application.routes.url_helpers.helpdesk_attachment_url(att, url_hash)
        expect(email_body).to include("<a href='#{url}'>#{att.content_file_name}</a>")
        url = Rails.application.routes.url_helpers.helpdesk_attachment_url(att_large_file, url_hash)
        expect(email_body).to include("<a href='#{url}'>#{att_large_file.content_file_name}</a>")
        expect(email_body).to include(formula_field_label)
        expect(email_body).to include('Welcome:')
        expect(email_body).to include(user_input_value)
        expect(email_body).to include(item.name)
      end

      it 'Verify email notification does not include empty RTE field', testID: %w(61793803 61791428) do
        make_account_current
        empty_rte_label = "Empty RTE Field #{Time.now.to_i}"
        item = create_service_item_with_rte_field(category.id, label_value: empty_rte_label)
        rich_text_field = item.flat_fields.find { |f| f.type_as_token == 'rich_text' }
        service_request_id = place_service_request(item, { "#{rich_text_field.api_name}": nil }, agent_user, headers)
        make_account_current
        service_request = Account.current.tickets.find_by(display_id: service_request_id)
        expect(service_request).to be_present
        delivered_mails = @mock_smtp.delivered_mails
        expect(delivered_mails).not_to be_empty
        delivered_mail = delivered_mails.find { |mail| mail.to.include?(agent_user.email) }
        expect(delivered_mail).to be_present
        email_body = delivered_mail.html_part.body.encoded
        expect(email_body).to include('Service Item Details:')
        expect(email_body).not_to include(empty_rte_label)
      end

      it 'Verify email notification does not include empty attachment field', testID: %w(61793804 61791429) do
        make_account_current
        empty_attachment_label = "Empty Attachment Field #{Time.now.to_i}"
        item = create_service_item_with_attachment_field(category.id, label_value: empty_attachment_label, max_attachment_limit: 3)
        service_request_id = place_service_request(item, {}, agent_user, headers)
        make_account_current
        service_request = Account.current.tickets.find_by(display_id: service_request_id)
        expect(service_request).to be_present
        delivered_mails = @mock_smtp.delivered_mails
        expect(delivered_mails).not_to be_empty
        delivered_mail = delivered_mails.find { |mail| mail.to.include?(agent_user.email) }
        expect(delivered_mail).to be_present
        email_body = delivered_mail.html_part.body.encoded
        expect(email_body).to include('Service Item Details:')
        expect(email_body).not_to include(empty_attachment_label)
      end

      it 'Verify email notification does not include empty formula field', testID: %w(61793805 61793806 61791431 61791430) do
        make_account_current
        empty_formula_label = "Empty Formula Field #{Time.now.to_i}"
        item = create_service_item(category.id, visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published], workspace_id: Workspace.primary_workspace_display_id, applicable_to_workspace_ids: [Workspace.primary_workspace_display_id])
        text_field = get_field({ type: :custom_text, label: 'Input Text For Formula' })
        item.fields = [text_field]
        item.save!
        item.reload
        created_text_field = item.flat_fields.find { |f| f.type_as_token == 'text' }
        formula_field = get_field({
          type: :custom_decimal,
          formula: true,
          label: empty_formula_label,
          expression: ''
        })
        existing_fields_as_json = item.fields.map(&:as_json)
        item.fields = existing_fields_as_json + [formula_field]
        item.save!
        item.reload
        allow(ExpressionEvaluationService).to receive(:call).and_return({
          success: true,
          results: [{ 'result' => nil }]
        })
        service_request_id = place_service_request(item, { "#{created_text_field.api_name}": 'Test' }, agent_user, headers)
        make_account_current
        service_request = Account.current.tickets.find_by(display_id: service_request_id)
        expect(service_request).to be_present
        delivered_mails = @mock_smtp.delivered_mails
        expect(delivered_mails).not_to be_empty
        delivered_mail = delivered_mails.find { |mail| mail.to.include?(agent_user.email) }
        expect(delivered_mail).to be_present
        email_body = delivered_mail.html_part.body.encoded
        expect(email_body).to include('Service Item Details:')
        expect(email_body).not_to include(empty_formula_label)
        expect(email_body).to include(created_text_field.label)
      end
    end
  end
end
