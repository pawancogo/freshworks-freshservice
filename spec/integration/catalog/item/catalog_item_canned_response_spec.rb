# frozen_string_literal: true

::RSpec.describe 'Catalog Item Canned Response Placeholders (Bundled Service Item)', type: :request do
  include ::Catalog::ItemHelper
  include ::AttachmentHelper
  include CannedResponsesHelper

  before_all do
    @account = make_account_current
  end

  before do
    @agent = agent_user
  end

  let(:agent_user) { create(:user_agent) }
  let(:rte_html_content) { '<p>This is <strong>bold</strong> and <em>italic</em> text with <a href="example.com">link</a></p>' }
  let(:headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'Authorization' => generate_authorization_header(agent_user)
    }
  end

  let(:category) { create_service_category }

  def place_bundle_service_request(parent_item, parent_custom_fields, child_items_payload, agent_user, headers)
    Sidekiq::Testing.inline! do
      post "/api/_/catalog/service-items/#{parent_item.display_id}/place-request",
           params: {
             email: agent_user.email,
             custom_fields: parent_custom_fields,
             child_items: child_items_payload
           }.to_json,
           headers: headers
    end
    expect(response).to have_http_status(:ok)
    json = parsed_response
    service_request_id = json['service_request']['id']
    expect(service_request_id).to be_present
    service_request_id
  end

  def place_service_request(catalog_item, custom_fields, agent_user, headers)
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

  def ticket_from_service_request_id(service_request_id)
    make_account_current
    ticket = Account.current.tickets.find_by(display_id: service_request_id)
    expect(ticket).to be_present
    ticket
  end

  def create_canned_response_for_workspace(workspace:, content_html:, title: nil)
    folder = create_cr_folder(workspace_id: workspace.display_id)
    create_response(
      get_ca_params(
        title: title || "Canned response #{Time.now.to_i}",
        content_html: content_html,
        visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents]
      ).merge(workspace_id: workspace.display_id, folder_id: folder.id)
    )
  end

  def get_resolved_canned_response_content(canned_response, ticket)
    get "/api/_/canned_responses/#{canned_response.id}",
        params: { ticket_id: ticket.display_id },
        headers: headers
    expect(response).to have_http_status(:ok)
    expect(response.content_type).to include('application/json')
    json = parsed_response
    expect(json['canned_response']).to be_present
    content_html = json.dig('canned_response', 'content_html')
    expect(content_html).to be_present
    content_html
  end

  describe 'GET /api/_/canned_responses/:id with ticket_id (placeholder resolution)' do
    context 'Bundled service item and canned response with service item placeholders' do
      before do
        make_account_current
        enable_feature(:service_catalog)
        enable_feature(:rte_fields)
        enable_feature(:formula_attachment_fields)
        enable_flag(:itsm_sr_new_fields)
        Account.current.enable_support_v2
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
      end

      after do
        make_account_current
        disable_feature(:service_catalog)
        disable_feature(:rte_fields)
        disable_feature(:formula_attachment_fields)
        clear_flag(:itsm_sr_new_fields)
        Account.current.disable_support_v2
      end

      it 'Verify canned response resolves service_item_fields and visible_service_item_fields with RTE, formula and attachment across all items in bundle', testID: %w(61791619 61791615 61791614 61791616 61791589) do
        make_account_current
        workspace = Workspace.primary_workspace

        # Parent item: text, RTE, attachment, formula (concat of text + item name)
        parent_text_label = "Parent Text Field #{Time.now.to_i}"
        rte_label = "Parent RTE Field #{Time.now.to_i}"
        attachment_label = "Parent Attachment Field #{Time.now.to_i}"
        formula_label = "Parent Formula Field #{Time.now.to_i}"
        parent_item = create_service_item(
          category.id,
          visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published],
          workspace_id: Workspace.primary_workspace_display_id,
          applicable_to_workspace_ids: [Workspace.primary_workspace_display_id]
        )
        text_field = get_field({ type: :custom_text, label: parent_text_label })
        rte_field = get_field({ type: :custom_rich_text, label: rte_label })
        attachment_field = get_field({ type: :custom_attachment, label: attachment_label, max_attachment_limit: 2 })
        parent_item.fields = [text_field, rte_field, attachment_field]
        parent_item.save!
        parent_item.reload
        created_text_field = parent_item.flat_fields.find { |f| f.type_as_token == 'text' }
        text_field_name_without_suffix = created_text_field.name.sub(/_\d+$/, '')
        formula_field = get_field({
          type: :custom_text,
          formula: true,
          label: formula_label,
          expression: "concat('Welcome: ', '{{#{text_field_name_without_suffix}}}', ' - Service: ', '{{name}}')"
        })
        parent_item.fields = parent_item.fields.map(&:as_json) + [formula_field]
        parent_item.save!
        parent_item.reload
        parent_text_field = parent_item.flat_fields.find { |f| f.type_as_token == 'text' && !f.formula_field? }
        parent_rte_field = parent_item.flat_fields.find { |f| f.type_as_token == 'rich_text' }
        parent_attachment_field = parent_item.flat_fields.find { |f| f.type_as_token == 'attachment' }
        parent_formula_field = parent_item.flat_fields.find(&:formula_field?)
        expect(parent_formula_field).to be_present

        # Child item with text field
        child_label = "Child Item Field #{Time.now.to_i}"
        child_item = create_service_item(
          category.id,
          visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published],
          workspace_id: Workspace.primary_workspace_display_id,
          applicable_to_workspace_ids: [Workspace.primary_workspace_display_id]
        )
        child_item.fields = [get_field({ type: :custom_text, label: child_label })]
        child_item.save!
        child_item.reload
        child_text_field = child_item.flat_fields.find { |f| f.type_as_token == 'text' }
        make_item_as_bundle_item(parent_item, child_item, true)

        parent_text_value = 'ParentInput'
        child_value = 'ChildValue'
        att = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        parent_custom_fields = {
          parent_text_field.api_name => parent_text_value,
          parent_rte_field.api_name => rte_html_content,
          parent_attachment_field.api_name => [att.id]
        }
        child_items_payload = [
          { service_item_id: child_item.display_id, custom_fields: { child_text_field.api_name => child_value } }
        ]
        service_request_id = place_bundle_service_request(
          parent_item,
          parent_custom_fields,
          child_items_payload,
          agent_user,
          headers
        )

        ticket = ticket_from_service_request_id(service_request_id)
        expect(ticket.requested_catalog_items.size).to be >= 2

        canned_response = create_canned_response_for_workspace(
          workspace: workspace,
          content_html: '<p>Service request details:</p>{{ticket.service_item_fields}}<p>Visible fields:</p>{{ticket.visible_service_item_fields}}',
          title: "Canned response for bundle #{Time.now.to_i}"
        )
        content_html = get_resolved_canned_response_content(canned_response, ticket)

        # Resolved content must include data from all service items (parent + child)
        expect(content_html).to include(parent_item.name)
        expect(content_html).to include(child_item.name)
        expect(content_html).to include(parent_text_label)
        expect(content_html).to include(child_label)
        expect(content_html).to include(parent_text_value)
        expect(content_html).to include(child_value)

        # RTE field: label and HTML content (bold, italic, link)
        expect(content_html).to include(rte_label)
        expect(content_html).to include('<strong>bold</strong>')
        expect(content_html).to include('<em>italic</em>')
        expect(content_html).to include('example.com')

        # Formula field: label and resolved value (Welcome:, user input, item name)
        expect(content_html).to include(formula_label)
        expect(content_html).to include('Welcome:')
        expect(content_html).to include(parent_text_value)
        expect(content_html).to include(parent_item.name)

        # Attachment field: label and file name (and link)
        expect(content_html).to include(attachment_label)
        expect(content_html).to include(att.content_file_name)
        expect(content_html).to include('<a href=')

        # Raw placeholder syntax must not appear
        expect(content_html).not_to include('{{ticket.service_item_fields}}')
        expect(content_html).not_to include('{{ticket.visible_service_item_fields}}')
      end

      it 'Verify for section fields containing RTE/Attachment/Formula, canned response resolves service_item_fields and visible_service_item_fields as expected', testID: %w(61791618 61791577 61791576 61791575) do
        make_account_current
        workspace = Workspace.primary_workspace

        # Section with text, RTE, attachment, formula (formula uses {{name}} only for simplicity)
        section_text_label = "Section Text #{Time.now.to_i}"
        section_rte_label = "Section RTE #{Time.now.to_i}"
        section_attachment_label = "Section Attachment #{Time.now.to_i}"
        section_formula_label = "Section Formula #{Time.now.to_i}"
        section = get_field({ type: :custom_dropdown, generate_id: true, required: false })
        section[:field_options][:isSection] = true
        section[:field_options][:section_info] = []
        section[:fields] = []

        section_text_field = get_field({ type: :custom_text, label: section_text_label, generate_id: true })
        section_rte_field = get_field({ type: :custom_rich_text, label: section_rte_label, generate_id: true })
        section_attachment_field = get_field({ type: :custom_attachment, label: section_attachment_label, max_attachment_limit: 2, generate_id: true })
        section[:fields] << section_text_field << section_rte_field << section_attachment_field

        section_formula_field = get_field({
          type: :custom_text,
          formula: true,
          label: section_formula_label,
          expression: "concat('Welcome: ', '{{name}}')",
          generate_id: true
        })
        section[:fields] << section_formula_field

        first_choice = section[:choices].first
        field_ids = section[:fields].map { |f| f[:id] }
        first_choice[:dependent_ids] = { field: field_ids }
        section[:field_options][:section_info] << { sectionFields: field_ids, sectionChoices: [first_choice[:value]] }
        section[:field_options][:section_info] = section[:field_options][:section_info].to_json

        item = create_service_item(
          category.id,
          visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published],
          workspace_id: Workspace.primary_workspace_display_id,
          applicable_to_workspace_ids: [Workspace.primary_workspace_display_id]
        )
        item.fields = [section]
        item.save!
        item.reload

        section_dropdown = item.fields.find(&:has_section?)
        section_text = item.flat_fields.find { |f| f.type_as_token == 'text' && !f.formula_field? }
        section_rte = item.flat_fields.find { |f| f.type_as_token == 'rich_text' }
        section_attachment = item.flat_fields.find { |f| f.type_as_token == 'attachment' }
        section_formula = item.flat_fields.find(&:formula_field?)
        expect(section_dropdown).to be_present
        expect(section_formula).to be_present

        section_choice_value = first_choice[:value]
        section_text_value = 'SectionTextValue'
        att = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        # Place-request API expects custom_fields keys to match field api_name (without _account_id); validator sanitizes by appending _account_id
        custom_fields = {
          section_dropdown.api_name => section_choice_value,
          section_text.api_name => section_text_value,
          section_rte.api_name => rte_html_content,
          section_attachment.api_name => [att.id]
        }.stringify_keys

        service_request_id = place_service_request(item, custom_fields, agent_user, headers)

        ticket = ticket_from_service_request_id(service_request_id)
        expect(ticket.requested_catalog_items.size).to eq(1)

        canned_response = create_canned_response_for_workspace(
          workspace: workspace,
          content_html: '<p>Details:</p>{{ticket.service_item_fields}}<p>Visible:</p>{{ticket.visible_service_item_fields}}',
          title: "Canned response for section fields #{Time.now.to_i}"
        )
        content_html = get_resolved_canned_response_content(canned_response, ticket)

        # Resolved content must include item name and section field labels/values
        expect(content_html).to include(item.name)
        expect(content_html).to include(section_text_label)
        expect(content_html).to include(section_rte_label)
        expect(content_html).to include(section_attachment_label)
        expect(content_html).to include(section_formula_label)
        expect(content_html).to include(section_text_value)

        # RTE: HTML content (bold, italic, link)
        expect(content_html).to include('<strong>bold</strong>')
        expect(content_html).to include('<em>italic</em>')
        expect(content_html).to include('example.com')

        # Formula: label and resolved value (Welcome:, item name)
        expect(content_html).to include('Welcome:')
        expect(content_html).to include(item.name)

        # Attachment: label and file name (and link)
        expect(content_html).to include(att.content_file_name)
        expect(content_html).to include('<a href=')

        # Raw placeholders must not appear
        expect(content_html).not_to include('{{ticket.service_item_fields}}')
        expect(content_html).not_to include('{{ticket.visible_service_item_fields}}')
      end

      it 'Verify when email placeholder for all visible fields is configured in canned response, fields are rendered in resolved content based on field properties (visibility)', testID: '61791617' do
        make_account_current
        workspace = Workspace.primary_workspace

        # Service item with one field visible to requester and one not (displayed_to_requester)
        visible_label = "Visible To Requester Field #{Time.now.to_i}"
        hidden_label = "Hidden From Requester Field #{Time.now.to_i}"
        visible_field = get_field({ type: :custom_text, label: visible_label, visible_in_portal: true })
        hidden_field = get_field({ type: :custom_text, label: hidden_label, visible_in_portal: false })
        item = create_service_item(
          category.id,
          visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published],
          workspace_id: Workspace.primary_workspace_display_id,
          applicable_to_workspace_ids: [Workspace.primary_workspace_display_id]
        )
        item.fields = [visible_field, hidden_field]
        item.save!
        item.reload
        text_fields = item.flat_fields.select { |f| f.type_as_token == 'text' }
        visible_field_obj = text_fields.find { |f| f.field_options[:displayed_to_requester].to_s == 'true' }
        hidden_field_obj = text_fields.find { |f| f.field_options[:displayed_to_requester].to_s == 'false' }
        expect(visible_field_obj).to be_present
        expect(hidden_field_obj).to be_present

        visible_value = 'VisibleValue'
        hidden_value = 'HiddenValue'
        custom_fields = {
          visible_field_obj.api_name => visible_value,
          hidden_field_obj.api_name => hidden_value
        }.stringify_keys
        service_request_id = place_service_request(item, custom_fields, agent_user, headers)

        ticket = ticket_from_service_request_id(service_request_id)

        canned_response = create_canned_response_for_workspace(
          workspace: workspace,
          content_html: '<p>Visible service item fields (for email):</p>{{ticket.visible_service_item_fields}}',
          title: "Canned response visible fields only #{Time.now.to_i}"
        )
        content_html = get_resolved_canned_response_content(canned_response, ticket)

        # visible_service_item_fields respects field properties: only displayed_to_requester fields are rendered (e.g. in email)
        expect(content_html).to include(visible_field_obj.label)
        expect(content_html).to include(visible_value)
        expect(content_html).not_to include(hidden_field_obj.label)
        expect(content_html).not_to include(hidden_value)
        expect(content_html).not_to include('{{ticket.visible_service_item_fields}}')
      end

      it 'Verify empty RTE, empty attachment, and empty formula fields are not included in canned response resolved content', testID: %w(61791580 61791579 61791578) do
        make_account_current
        workspace = Workspace.primary_workspace

        empty_rte_label = "Empty RTE Field #{Time.now.to_i}"
        empty_attachment_label = "Empty Attachment Field #{Time.now.to_i}"
        empty_formula_label = "Empty Formula Field #{Time.now.to_i}"
        text_label = "Input For Formula #{Time.now.to_i}"
        item = create_service_item(
          category.id,
          visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published],
          workspace_id: Workspace.primary_workspace_display_id,
          applicable_to_workspace_ids: [Workspace.primary_workspace_display_id]
        )
        text_field = get_field({ type: :custom_text, label: text_label })
        rte_field = get_field({ type: :custom_rich_text, label: empty_rte_label, required: false })
        attachment_field = get_field({ type: :custom_attachment, label: empty_attachment_label, max_attachment_limit: 2, required: false })
        item.fields = [text_field, rte_field, attachment_field]
        item.save!
        item.reload
        formula_field = get_field({
          type: :custom_decimal,
          formula: true,
          label: empty_formula_label,
          expression: ''
        })
        item.fields = item.fields.map(&:as_json) + [formula_field]
        item.save!
        item.reload
        text_field_obj = item.flat_fields.find { |f| f.type_as_token == 'text' && !f.formula_field? }

        allow(ExpressionEvaluationService).to receive(:call).and_return({ success: true, results: [{ 'result' => nil }] })
        custom_fields = { text_field_obj.api_name => 'FilledValue' }.stringify_keys
        service_request_id = place_service_request(item, custom_fields, agent_user, headers)

        ticket = ticket_from_service_request_id(service_request_id)

        canned_response = create_canned_response_for_workspace(
          workspace: workspace,
          content_html: '<p>Service item fields:</p>{{ticket.service_item_fields}}',
          title: "Canned response empty fields excluded #{Time.now.to_i}"
        )
        content_html = get_resolved_canned_response_content(canned_response, ticket)

        expect(content_html).to include(text_label)
        expect(content_html).to include('FilledValue')
        expect(content_html).not_to include(empty_rte_label)
        expect(content_html).not_to include(empty_attachment_label)
        expect(content_html).not_to include(empty_formula_label)
        expect(content_html).not_to include('{{ticket.service_item_fields}}')
      end

      it 'Verify formula field with invalid expression is treated as empty in canned response resolved content', testID: '61791581' do
        make_account_current
        workspace = Workspace.primary_workspace

        text_label = "Input Text #{Time.now.to_i}"
        invalid_formula_label = "Invalid Formula Field #{Time.now.to_i}"
        item = create_service_item(
          category.id,
          visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published],
          workspace_id: Workspace.primary_workspace_display_id,
          applicable_to_workspace_ids: [Workspace.primary_workspace_display_id]
        )
        text_field = get_field({ type: :custom_text, label: text_label })
        item.fields = [text_field]
        item.save!
        item.reload
        text_field_obj = item.flat_fields.find { |f| f.type_as_token == 'text' }
        invalid_formula_field = get_field({
          type: :custom_decimal,
          formula: true,
          label: invalid_formula_label,
          expression: '{{nonexistent_field_xyz}}'
        })
        item.fields = item.fields.map(&:as_json) + [invalid_formula_field]
        item.save!
        item.reload

        # Stub so formula evaluates to nil (invalid expression); use success: true so place_request completes
        allow(ExpressionEvaluationService).to receive(:call).and_return({ success: true, results: [{ 'result' => nil }] })
        custom_fields = { text_field_obj.api_name => 'SomeValue' }.stringify_keys
        service_request_id = place_service_request(item, custom_fields, agent_user, headers)

        ticket = ticket_from_service_request_id(service_request_id)

        canned_response = create_canned_response_for_workspace(
          workspace: workspace,
          content_html: '<p>Fields:</p>{{ticket.service_item_fields}}',
          title: "Canned response invalid formula excluded #{Time.now.to_i}"
        )
        content_html = get_resolved_canned_response_content(canned_response, ticket)

        expect(content_html).to include(text_label)
        expect(content_html).to include('SomeValue')
        expect(content_html).not_to include(invalid_formula_label)
        expect(content_html).not_to include('{{ticket.service_item_fields}}')
      end
    end
  end
end
