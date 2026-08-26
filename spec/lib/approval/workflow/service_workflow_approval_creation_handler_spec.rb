# frozen_string_literal: true
require 'securerandom'
require Rails.root.join('components/document_generator/spec/document_generator_helper.rb')

RSpec.describe ::Approval::Workflow::ServiceWorkflowApprovalCreationHandler do
  include ::Ticket::TicketsTestHelper
  include Itil::ChangeHelper
  include Itil::ApprovalsMicroserviceHelper
  include ::Catalog::ItemHelper
  include WorkflowsHelper
  setup :activate_authlogic
  before_all do
    @account.make_current
  end

  let(:act_on) { create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST)) }
  let(:va_action) { Object.new.extend(Va::Action) }
  let(:account) { @account }
  let(:workflow) { double('Workflow') }
  let(:rule) { double('Rule', workflow_id: 1, workflow: workflow) }
  let(:nxt_event) { double('WfEvent') }
  let(:act_on_change) { create_change }

  before do
    allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
    allow(va_action).to receive(:external_attr).and_return({rule: rule})
    allow(rule).to receive(:workflow_id).and_return(1)
    allow(rule).to receive(:workflow).and_return(workflow)
    allow(rule).to receive(:next_event).and_return(nxt_event)
    allow(rule).to receive(:collect_action_changes).and_return({ automation: {type: 14}, rule: rule })
    allow(rule).to receive(:set_action_change).and_return([{id: 1, name: 'Support'}, {id: 3, name: 'Dummy'}])
    allow(nxt_event).to receive(:approval_event?).and_return(true)
    allow(nxt_event).to receive(:invisible?).and_return(true)
    allow(nxt_event).to receive(:id).and_return(2)
  end

  def create_attachment(attachment_type, fixture_path)
    file = fixture_file_upload(fixture_path, 'text/plain', :binary)
    attachment = @account.safe_send(attachment_type).build({content: file})
    attachment.content_file_size = Faker::Number.number(digits: 3)
    attachment.skip_virus_detection = true
    attachment.save
    attachment
  end

  def create_doc_template(workspace, attachment = nil)
    doc_template = workspace.document_templates.new(name: Faker::Lorem.words(number: 10).join(' '), description: Faker::Lorem.paragraph(sentence_count: 3), state: :active, account_id: @account.id, esign_app_id: DocTemplate::Constants::NATIVE_APP_ID)
    doc_template.attachment = attachment if attachment.present?
    doc_template.save
    doc_template
  end

  def build_signer(order: 0)
    {
      name: Faker::Name.name,
      id: Faker::Number.number(digits: 5).to_i,
      x: Faker::Number.number(digits: 5).to_i,
      y: Faker::Number.number(digits: 5).to_i,
      height: Faker::Number.number(digits: 4).to_i,
      width: Faker::Number.number(digits: 4).to_i,
      order: order,
      page: Faker::Number.number(digits: 5).to_i
    }
  end

  def read_document_xml(zip_file)
    entry = zip_file.find { |e| e.name == 'word/document.xml' }
    return nil unless entry
    entry.get_input_stream.read.force_encoding('UTF-8')
  end

  context 'generate document' do
    it 'should auto generate document with all placeholders mapped' do
      primary_ws = Workspace.primary_workspace
      doc_fixture_path = 'spec/fixtures/files/tables.docx'
      attachment = create_attachment('itil_attachments', doc_fixture_path)
      document = create_doc_template(primary_ws, attachment)
      document.update(configs: {"placeholders" => ["{{current.date}}", "{{bank.address}}", "{{employee.name}}", "{{employee.salary}}", "{{purpose}}", "{{hr.signature}}", "{{employee.signature}}"]})
      configs = {
        subject: 'Request for {{requested_for}} : {{item.name}}',
        placeholder_mappings: {
          '{{current.date}}' => ['Today', true],
          '{{bank.address}}' => ['test', true],
          '{{employee.name}}' => ['test', true],
          '{{employee.salary}}' => ['1000', true],
          '{{purpose}}' => ['Tom & Jerry', true],
          '{{hr.signature}}' => ['5 > 3 && 2 < 4', true],
          '{{employee.signature}}' => ['hello', true]
        }
      }
      service_category = create_service_category(workspace_id: primary_ws.display_id)
      catalog_item = create_service_item(service_category.id, { item_type: Catalog::ItemConstants::ITEM_TYPE[:document], workspace_id: primary_ws.display_id, template_id: document.id, configs: configs })
      create_catalog_requested_item(act_on.id, catalog_item.id, 0, Catalog::ItemConstants::ITEM_TYPE[:document])
      va_action = Object.new.extend(Itil::Action)
      allow(va_action).to receive(:external_attr).and_return({rule: rule})
      rule.instance_variable_set('@actions_performed', [])
      allow(va_action).to receive(:act_hash).and_return({ name: "generate_document", value: catalog_item.id })
      allow(CloudAdapter::Lambda).to receive(:invoke).and_return(DocumentGeneratorHelper::MockLambdaResponse.new('Testing New', 200))
      stub_request(:get, /localhost.attachments.freshgenie.com/).to_return(status: 200, body: File.read(doc_fixture_path), headers: { 'Content-Type' => 'application/vnd.openxmlformats-officedocument.wordprocessingml.document' })
      allow_any_instance_of(Catalog::ItemFormField).to receive(:is_date_only?).and_return(true)
      # Mock FileConverter service to avoid FCS proxy errors
      allow_any_instance_of(FileConverter::Service).to receive(:call).and_return({ success: true, data: { file_size: 12345 } })
      Sidekiq::Testing.inline! do
        va_action.generate_document(act_on)
      end
end
    it 'should not auto generate document with mandatory placeholders not resolved' do
      primary_ws = Workspace.primary_workspace
      doc_fixture_path = 'spec/fixtures/files/tables.docx'
      attachment = create_attachment('itil_attachments', doc_fixture_path)
      document = create_doc_template(primary_ws, attachment)
      document.update(configs: {"placeholders" => ["{{current.date}}", "{{bank.address}}", "{{employee.name}}", "{{employee.salary}}", "{{purpose}}", "{{hr.signature}}", "{{employee.signature}}"]})
      configs = {
        subject: 'Request for {{requested_for}} : {{item.name}}',
        placeholder_mappings: {
          '{{current.date}}' => ['Today', true],
          '{{bank.address}}' => ['test', true],
          '{{employee.name}}' => ['', true],
          '{{employee.salary}}' => ['1000', true],
          '{{purpose}}' => ['Tom & Jerry', true],
          '{{hr.signature}}' => ['5 > 3 && 2 < 4', true],
          '{{employee.signature}}' => ['hello', true]
        }
      }
      service_category = create_service_category(workspace_id: primary_ws.display_id)
      catalog_item = create_service_item(service_category.id, { item_type: Catalog::ItemConstants::ITEM_TYPE[:document], workspace_id: primary_ws.display_id, template_id: document.id, configs: configs })
      create_catalog_requested_item(act_on.id, catalog_item.id, 0, Catalog::ItemConstants::ITEM_TYPE[:document])
      va_action = Object.new.extend(Itil::Action)
      allow(va_action).to receive(:external_attr).and_return({rule: rule})
      rule.instance_variable_set('@actions_performed', [])
      allow(va_action).to receive(:act_hash).and_return({ name: "generate_document", value: catalog_item.id })
      allow(CloudAdapter::Lambda).to receive(:invoke).and_return(DocumentGeneratorHelper::MockLambdaResponse.new('Testing New', 200))
      Sidekiq::Testing.inline! do
        va_action.generate_document(act_on)
      end
end
  end

  describe '#send approval mail' do
    context '#when act_on is a helpdesk ticket' do
      it '#case 1 : success flow with department head and reporting manager' do
        allow(va_action).to receive(:value).and_return([1, 2, -3, 0])
        allow(va_action).to receive(:act_hash).and_return({name: "send_approval_mail", value: "1", email_from: "1"})
        approvals_list = []
        approvals_list << scoped_approvals_microservice_base_response(options: { approvable_id: act_on.id, approvable_type: act_on.class.name, member_id: 1 })
        approvals_list << scoped_approvals_microservice_base_response(options: { approvable_id: act_on.id, approvable_type: act_on.class.name, member_id: 2 })
        mocked_response_hash = scoped_approvals_create_workflow(list_response: approvals_list)
        allow_any_instance_of(Approvals::V1::Private::Client).to receive(:create_workflow_approvals).and_return(mocked_response_hash)
        expect_any_instance_of(::Approval::Workflow::BaseApprovalWorkflowHelper).to receive(:send_approval_mail).and_call_original
        expect_any_instance_of(::Approval::Workflow::ServiceWorkflowApprovalCreationHandler).to receive(:create_approvals).and_call_original
        va_action.send_approval_mail(act_on)
      end

      it '#case 1 : should fail workflow generate_document' do
        primary_ws = Workspace.primary_workspace
        service_category = create_service_category(workspace_id: primary_ws.display_id)
        catalog_item = create_service_item(service_category.id, {workspace_id: primary_ws.display_id, configs: {"attachment_mandatory":false}})
        create_catalog_requested_item(act_on.id, catalog_item.id, 0)

        va_action = Object.new.extend(Itil::Action)
        allow(va_action).to receive(:external_attr).and_return({rule: rule})
        rule.instance_variable_set('@actions_performed', [])
        allow(va_action).to receive(:act_hash).and_return({ name: "generate_document", value: catalog_item.id })
        va_action.generate_document(act_on)
      end

      it 'should fail workflow generate_document when er_subflows' do
        Account.current.enable_er_wf_execution_job_id!
        Account.current.enable_er_subflows!
        primary_ws = Workspace.primary_workspace
        service_category = create_service_category(workspace_id: primary_ws.display_id)
        catalog_item = create_service_item(service_category.id,
                                           { workspace_id: primary_ws.display_id,
                                             configs: { "attachment_mandatory": false } })
        create_catalog_requested_item(act_on.id, catalog_item.id, 0)

        va_action = Object.new.extend(Itil::Action)
        allow(va_action).to receive(:external_attr).and_return({ rule: rule })
        rule.instance_variable_set('@actions_performed', [])
        rule.instance_variable_set('@action_changes', {})
        allow(va_action).to receive(:act_hash).and_return({ name: 'generate_document', value: catalog_item.id })
        error_msg = "Failed to generate the linked document because fulfillment option changed for the service item <b>#{catalog_item.name}</b>"

        va_action.generate_document(act_on)
        action_changes = rule.instance_variable_get(:@action_changes)
        expect(action_changes[:generate_document][:messages].count).to eq(1)
        expect(action_changes[:generate_document][:messages].first).to eq(error_msg)

        # appends if more generate_doc presents
        va_action.generate_document(act_on)
        action_changes = rule.instance_variable_get(:@action_changes)
        expect(action_changes[:generate_document][:messages].count).to eq(2)
        expect(action_changes[:generate_document][:messages].uniq.first).to eq(error_msg)
      ensure
        Account.current.clear_er_wf_execution_job_id!
        Account.current.clear_er_subflows!
      end

      it '#case 2 : should fail workflow generate_document' do
        doc_template_configs = {
          signature_info: [build_signer(order: 0)]
        }
        configs = {
          auto_gen_document: true,
          subject: 'Request for {{requested_for}} : {{item.name}}',
          doc_field_mapping: {
            '{{current.date}}' => '{{current_date}}',
            '{{bank_address}}' => 'Bank Name'
          },
          signature_list: [
            { label: doc_template_configs[:signature_info][0][:name], signeeName: Faker::Name.name, signeeEmail: Faker::Internet.email }
          ]
        }
        primary_ws = Workspace.primary_workspace
        doc_fixture_path = 'spec/fixtures/files/tables.docx'
        attachment = create_attachment('itil_attachments', doc_fixture_path)
        document = create_doc_template(primary_ws, attachment)
        service_category = create_service_category(workspace_id: primary_ws.display_id)
        catalog_item = create_service_item(service_category.id, { item_type: Catalog::ItemConstants::ITEM_TYPE[:document], workspace_id: primary_ws.display_id, template_id: document.id, configs: configs })
        create_catalog_requested_item(act_on.id, catalog_item.id, 0, Catalog::ItemConstants::ITEM_TYPE[:document])
        va_action = Object.new.extend(Itil::Action)
        allow(va_action).to receive(:external_attr).and_return({rule: rule})
        rule.instance_variable_set('@actions_performed', [])
        allow(va_action).to receive(:act_hash).and_return({ name: "generate_document", value: catalog_item.id })
        va_action.generate_document(act_on)
      end

      it '#case 3 : should fail generate document for incorrect placeholder mapping' do
        configs = {
          subject: 'Request for {{requested_for}} : {{item.name}}'
        }
        primary_ws = Workspace.primary_workspace
        doc_fixture_path = 'spec/fixtures/files/tables.docx'
        attachment = create_attachment('itil_attachments', doc_fixture_path)
        document = create_doc_template(primary_ws, attachment)
        service_category = create_service_category(workspace_id: primary_ws.display_id)
        catalog_item = create_service_item(service_category.id, { item_type: Catalog::ItemConstants::ITEM_TYPE[:document], workspace_id: primary_ws.display_id, template_id: document.id, configs: configs })
        create_catalog_requested_item(act_on.id, catalog_item.id, 0)

        va_action = Object.new.extend(Itil::Action)
        allow(va_action).to receive(:external_attr).and_return({rule: rule})
        rule.instance_variable_set('@actions_performed', [])
        allow(va_action).to receive(:act_hash).and_return({ name: "generate_document", value: catalog_item.id })
        va_action.generate_document(act_on)
      end

      it '#case 4 : should auto generate document' do
        configs = {
          subject: 'Request for {{requested_for}} : {{item.name}}',
          doc_field_mapping: {
            '{{current.date}}' => '{{current_date}}',
            '{{bank_address}}' => 'Bank Name'
          }
        }
        primary_ws = Workspace.primary_workspace
        doc_fixture_path = 'spec/fixtures/files/tables.docx'
        attachment = create_attachment('itil_attachments', doc_fixture_path)
        document = create_doc_template(primary_ws, attachment)
        service_category = create_service_category(workspace_id: primary_ws.display_id)
        catalog_item = create_service_item(service_category.id, { item_type: Catalog::ItemConstants::ITEM_TYPE[:document], workspace_id: primary_ws.display_id, template_id: document.id, configs: configs })
        create_catalog_requested_item(act_on.id, catalog_item.id, 0)

        va_action = Object.new.extend(Itil::Action)
        allow(va_action).to receive(:external_attr).and_return({rule: rule})
        rule.instance_variable_set('@actions_performed', [])
        allow(va_action).to receive(:act_hash).and_return({ name: "generate_document", value: catalog_item.id })
        va_action.generate_document(act_on)
      end

      it '#case 1 : with redis key logging_for_approval_workflow_enabled : success flow with department head and reporting manager' do
        allow_any_instance_of(Account).to receive(:logging_for_approval_workflow?).and_return(true)
        allow(va_action).to receive(:value).and_return([1, 2, -3, 0])
        allow(va_action).to receive(:act_hash).and_return({name: "send_approval_mail", value: "1", email_from: "1"})
        approvals_list = []
        approvals_list << scoped_approvals_microservice_base_response(options: { approvable_id: act_on.id, approvable_type: act_on.class.name, member_id: 1 })
        approvals_list << scoped_approvals_microservice_base_response(options: { approvable_id: act_on.id, approvable_type: act_on.class.name, member_id: 2 })
        mocked_response_hash = scoped_approvals_create_workflow(list_response: approvals_list)
        allow_any_instance_of(Approvals::V1::Private::Client).to receive(:create_workflow_approvals).and_return(mocked_response_hash)
        expect_any_instance_of(::Approval::Workflow::BaseApprovalWorkflowHelper).to receive(:send_approval_mail).and_call_original
        expect_any_instance_of(::Approval::Workflow::ServiceWorkflowApprovalCreationHandler).to receive(:create_approvals).and_call_original
        va_action.send_approval_mail(act_on)
      end

      it '#case 1.1 : when look_up_data? is enabled' do
        allow(va_action).to receive(:value).and_return([1, 2, -3, 0])
        allow_any_instance_of(described_class).to receive(:lookup_data?).and_return(true)
        allow(va_action).to receive(:act_hash).and_return({name: "send_approval_mail", value: "1", email_from: "1"})
        allow(act_on).to receive(:service_request?).and_return(true)
        allow_any_instance_of(described_class).to receive(:service_request_lookup?).and_return(true)
        allow_any_instance_of(described_class).to receive(:handle_lookup_fields).and_return(nil)
        approvals_list = []
        approvals_list << scoped_approvals_microservice_base_response(options: { approvable_id: act_on.id, approvable_type: act_on.class.name, member_id: 1 })
        approvals_list << scoped_approvals_microservice_base_response(options: { approvable_id: act_on.id, approvable_type: act_on.class.name, member_id: 2 })
        mocked_response_hash = scoped_approvals_create_workflow(list_response: approvals_list)
        allow_any_instance_of(Approvals::V1::Private::Client).to receive(:create_workflow_approvals).and_return(mocked_response_hash)
        expect_any_instance_of(described_class).to receive(:handle_lookup_data).and_return(nil)
        expect_any_instance_of(::Approval::Workflow::BaseApprovalWorkflowHelper).to receive(:send_approval_mail).and_call_original
        expect_any_instance_of(::Approval::Workflow::ServiceWorkflowApprovalCreationHandler).to receive(:create_approvals).and_call_original
        va_action.send_approval_mail(act_on)
      end

      it '#case 1.1 : with redis key logging_for_approval_workflow_enabled : when look_up_data? is enabled' do
        allow_any_instance_of(Account).to receive(:logging_for_approval_workflow?).and_return(true)
        allow(va_action).to receive(:value).and_return([1, 2, -3, 0])
        allow_any_instance_of(described_class).to receive(:lookup_data?).and_return(true)
        allow(va_action).to receive(:act_hash).and_return({name: "send_approval_mail", value: "1", email_from: "1"})
        allow(act_on).to receive(:service_request?).and_return(true)
        allow_any_instance_of(described_class).to receive(:service_request_lookup?).and_return(true)
        allow_any_instance_of(described_class).to receive(:handle_lookup_fields).and_return(nil)
        approvals_list = []
        approvals_list << scoped_approvals_microservice_base_response(options: { approvable_id: act_on.id, approvable_type: act_on.class.name, member_id: 1 })
        approvals_list << scoped_approvals_microservice_base_response(options: { approvable_id: act_on.id, approvable_type: act_on.class.name, member_id: 2 })
        mocked_response_hash = scoped_approvals_create_workflow(list_response: approvals_list)
        allow_any_instance_of(Approvals::V1::Private::Client).to receive(:create_workflow_approvals).and_return(mocked_response_hash)
        expect_any_instance_of(described_class).to receive(:handle_lookup_data).and_return(nil)
        expect_any_instance_of(::Approval::Workflow::BaseApprovalWorkflowHelper).to receive(:send_approval_mail).and_call_original
        expect_any_instance_of(::Approval::Workflow::ServiceWorkflowApprovalCreationHandler).to receive(:create_approvals).and_call_original
        va_action.send_approval_mail(act_on)
      end

      it '#case 1.2 : when ticket not service_request?' do
        allow(va_action).to receive(:value).and_return([1, 2, -3, 0])
        allow_any_instance_of(described_class).to receive(:lookup_data?).and_return(true)
        allow(va_action).to receive(:act_hash).and_return({name: "send_approval_mail", value: "1", email_from: "1"})
        allow(act_on).to receive(:service_request?).and_return(false)
        allow_any_instance_of(described_class).to receive(:service_request_lookup?).and_return(true)
        allow_any_instance_of(described_class).to receive(:handle_lookup_fields).and_return(nil)
        approvals_list = []
        approvals_list << scoped_approvals_microservice_base_response(options: { approvable_id: act_on.id, approvable_type: act_on.class.name, member_id: 1 })
        approvals_list << scoped_approvals_microservice_base_response(options: { approvable_id: act_on.id, approvable_type: act_on.class.name, member_id: 2 })
        mocked_response_hash = scoped_approvals_create_workflow(list_response: approvals_list)
        allow_any_instance_of(Approvals::V1::Private::Client).to receive(:create_workflow_approvals).and_return(mocked_response_hash)
        expect_any_instance_of(described_class).not_to receive(:handle_lookup_data).and_return(nil)
        expect_any_instance_of(::Approval::Workflow::BaseApprovalWorkflowHelper).not_to receive(:send_approval_mail).and_call_original
        expect_any_instance_of(::Approval::Workflow::ServiceWorkflowApprovalCreationHandler).not_to receive(:create_approvals).and_call_original
        va_action.send_approval_mail(act_on)
      end

      it '#case 1.4 : act_on is an onboarding ticket' do
        allow(va_action).to receive(:value).and_return([1, 2, -3, 0])
        allow(act_on).to receive(:onboarding?).and_return(true)
        allow(va_action).to receive(:act_hash).and_return({name: "send_approval_mail", value: "1", email_from: "1"})
        approvals_list = []
        approvals_list << scoped_approvals_microservice_base_response(options: { approvable_id: act_on.id, approvable_type: act_on.class.name, member_id: 1 })
        approvals_list << scoped_approvals_microservice_base_response(options: { approvable_id: act_on.id, approvable_type: act_on.class.name, member_id: 2 })
        mocked_response_hash = scoped_approvals_create_workflow(list_response: approvals_list)
        allow_any_instance_of(Approvals::V1::Private::Client).to receive(:create_workflow_approvals).and_return(mocked_response_hash)
        expect_any_instance_of(::Approval::Workflow::BaseApprovalWorkflowHelper).to receive(:send_approval_mail).and_call_original
        expect_any_instance_of(::Approval::Workflow::ServiceWorkflowApprovalCreationHandler).to receive(:create_approvals).and_call_original
        va_action.send_approval_mail(act_on)
      end

      it '#case 2 : success flow without department head and reporting manager' do
        allow(va_action).to receive(:value).and_return('1,2')
        allow(va_action).to receive(:act_hash).and_return({name: 'send_approval_mail', value: '1', email_from: '1', approval_type: '1'})
        allow(va_action).to receive(:fetch_system_changes).and_return({})
        approvals_list = []
        approvals_list << scoped_approvals_microservice_base_response(options: { approvable_id: act_on.id, approvable_type: act_on.class.name, member_id: 1 })
        approvals_list << scoped_approvals_microservice_base_response(options: { approvable_id: act_on.id, approvable_type: act_on.class.name, member_id: 2 })
        mocked_response_hash = scoped_approvals_create_workflow(list_response: approvals_list)
        allow_any_instance_of(Approvals::V1::Private::Client).to receive(:create_workflow_approvals).and_return(mocked_response_hash)
        expect_any_instance_of(::Approval::Workflow::BaseApprovalWorkflowHelper).to receive(:send_approval_mail).and_call_original
        expect_any_instance_of(::Approval::Workflow::ServiceWorkflowApprovalCreationHandler).to receive(:create_approvals).and_call_original
        va_action.send_approval_mail(act_on)
      end

      it '#case 2.1 : when next event is not approval event' do
        allow(va_action).to receive(:value).and_return('1,2')
        allow(va_action).to receive(:act_hash).and_return({name: 'send_approval_mail', value: '1', email_from: '1', approval_type: '1'})
        allow(va_action).to receive(:fetch_system_changes).and_return({})
        allow(nxt_event).to receive(:approval_event?).and_return(false)
        approvals_list = []
        approvals_list << scoped_approvals_microservice_base_response(options: { approvable_id: act_on.id, approvable_type: act_on.class.name, member_id: 1 })
        approvals_list << scoped_approvals_microservice_base_response(options: { approvable_id: act_on.id, approvable_type: act_on.class.name, member_id: 2 })
        mocked_response_hash = scoped_approvals_create_workflow(list_response: approvals_list)
        allow_any_instance_of(Approvals::V1::Private::Client).to receive(:create_workflow_approvals).and_return(mocked_response_hash)
        expect_any_instance_of(::Approval::Workflow::BaseApprovalWorkflowHelper).to receive(:send_approval_mail).and_call_original
        expect_any_instance_of(::Approval::Workflow::ServiceWorkflowApprovalCreationHandler).to receive(:create_approvals).and_call_original
        va_action.send_approval_mail(act_on)
      end

      it '#case 3 : success flow when value from rule is an array' do
        allow(va_action).to receive(:value).and_return([1, 2])
        allow(va_action).to receive(:act_hash).and_return({name: "send_approval_mail", value: "1", email_from: "1"})
        approvals_list = []
        approvals_list << scoped_approvals_microservice_base_response(options: { approvable_id: act_on.id, approvable_type: act_on.class.name, member_id: 1 })
        approvals_list << scoped_approvals_microservice_base_response(options: { approvable_id: act_on.id, approvable_type: act_on.class.name, member_id: 2 })
        mocked_response_hash = scoped_approvals_create_workflow(list_response: approvals_list)
        allow_any_instance_of(Approvals::V1::Private::Client).to receive(:create_workflow_approvals).and_return(mocked_response_hash)
        expect_any_instance_of(::Approval::Workflow::BaseApprovalWorkflowHelper).to receive(:send_approval_mail).and_call_original
        expect_any_instance_of(::Approval::Workflow::ServiceWorkflowApprovalCreationHandler).to receive(:create_approvals).and_call_original
        va_action.send_approval_mail(act_on)
      end

      it '#case 4 : flow when value is empty' do
        allow(va_action).to receive(:value).and_return('')
        allow(va_action).to receive(:act_hash).and_return({name: "send_approval_mail", value: "1", email_from: "1"})
        expect_any_instance_of(::Approval::Workflow::BaseApprovalWorkflowHelper).to receive(:send_approval_mail).and_call_original
        expect_any_instance_of(::Approval::Workflow::ServiceWorkflowApprovalCreationHandler).not_to receive(:create_approvals).and_call_original
        va_action.send_approval_mail(act_on)
      end

      it '#case 5 : flow when value is empty and act_on has owner and no rule' do
        allow(va_action).to receive(:value).and_return('')
        allow(va_action).to receive(:external_attr).and_return({})
        allow(va_action).to receive(:act_hash).and_return({name: "send_approval_mail", value: "1", email_from: "1"})
        allow(act_on).to receive(:owner).and_return(User.first)
        expect_any_instance_of(::Approval::Workflow::BaseApprovalWorkflowHelper).to receive(:send_approval_mail).and_call_original
        expect_any_instance_of(::Approval::Workflow::ServiceWorkflowApprovalCreationHandler).not_to receive(:create_approvals).and_call_original
        va_action.send_approval_mail(act_on)
      end

      it '#case 6 : when rule does not exist' do
        allow(va_action).to receive(:value).and_return([1, 2, -3, 0])
        allow(va_action).to receive(:act_hash).and_return({name: "send_approval_mail", value: "1", email_from: "1"})
        allow(va_action).to receive(:external_attr).and_return({})
        allow_any_instance_of(Approvals::V1::Private::Client)
          .to receive(:create_workflow_approvals).and_return( {})
        expect_any_instance_of(::Approval::Workflow::BaseApprovalWorkflowHelper).to receive(:send_approval_mail).and_call_original
        expect_any_instance_of(::Approval::Workflow::ServiceWorkflowApprovalCreationHandler).to receive(:create_approvals).and_call_original
        va_action.send_approval_mail(act_on)
      end

      it '#case 7 : when service call fails' do
        allow_any_instance_of(::Workflow::Exceptions::ExceptionHandler).to receive(:handle_grpc_failure).and_return(nil)
        allow(va_action).to receive(:value).and_return([1, 2, -3, 0])
        allow(va_action).to receive(:act_hash).and_return({name: "send_approval_mail", value: "1", email_from: "1"})
        allow(va_action).to receive(:external_attr).and_return({})
        expect_any_instance_of(::Approval::Workflow::BaseApprovalWorkflowHelper).to receive(:send_approval_mail).and_call_original
        expect_any_instance_of(::Approval::Workflow::ServiceWorkflowApprovalCreationHandler).to receive(:create_approvals).and_call_original
        va_action.send_approval_mail(act_on)
      end

      it '#case 8 : when service call fails' do
        allow_any_instance_of(::Workflow::Exceptions::ExceptionHandler).to receive(:handle_grpc_failure).and_return(nil)
        allow(va_action).to receive(:value).and_return([1, 2, -3, 0])
        allow(va_action).to receive(:act_hash).and_return({name: "send_approval_mail", value: "1", email_from: "1"})
        allow(va_action).to receive(:external_attr).and_return({})
        expect_any_instance_of(::Approval::Workflow::BaseApprovalWorkflowHelper).to receive(:send_approval_mail).and_call_original
        expect_any_instance_of(::Approval::Workflow::ServiceWorkflowApprovalCreationHandler).to receive(:create_approvals).and_call_original
        va_action.send_approval_mail(act_on)
      end

      it 'updates approval status for ticket' do
        allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(false)
        allow(va_action).to receive(:value).and_return([1, 2, -3, 0])
        allow(va_action).to receive(:act_hash).and_return({name: "send_approval_mail", value: "1", email_from: "1"})
        approvals_list = []
        approvals_list << scoped_approvals_microservice_base_response(options: { approvable_id: act_on.id, approvable_type: act_on.class.name, member_id: 1, approval_level_status: 0 })
        mocked_response_hash = scoped_approvals_create_workflow(list_response: approvals_list)
        allow_any_instance_of(Approvals::V1::Private::Client).to receive(:create_workflow_approvals).and_return(mocked_response_hash)
        expect_any_instance_of(::Approval::Workflow::BaseApprovalWorkflowHelper).to receive(:send_approval_mail).and_call_original
        expect_any_instance_of(::Approval::Workflow::ServiceWorkflowApprovalCreationHandler).to receive(:create_approvals).and_call_original
        va_action.send_approval_mail(act_on)
        expect(act_on.approval_status).to eq(0)
      end

      it 'approval status should not be updated if approvals are empty' do
        allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(false)
        allow(va_action).to receive(:value).and_return([1, 2, -3, 0])
        allow(va_action).to receive(:act_hash).and_return({name: "send_approval_mail", value: "1", email_from: "1"})
        approvals_list = []
        mocked_response_hash = scoped_approvals_create_workflow(list_response: approvals_list)
        allow_any_instance_of(Approvals::V1::Private::Client).to receive(:create_workflow_approvals).and_return(mocked_response_hash)
        expect_any_instance_of(::Approval::Workflow::BaseApprovalWorkflowHelper).to receive(:send_approval_mail).and_call_original
        expect_any_instance_of(::Approval::Workflow::ServiceWorkflowApprovalCreationHandler).to receive(:create_approvals).and_call_original
        va_action.send_approval_mail(act_on)
        expect(act_on.approval_status).to eq(4)
      end
    end

    context  'when act_on is a change' do
      it '#case 9 : success flow with department head and reporting manager' do
        allow(va_action).to receive(:value).and_return([1, 2, -10])
        allow_any_instance_of(described_class).to receive(:lookup_data?).and_return(true)
        allow_any_instance_of(described_class).to receive(:handle_lookup_data).and_return(nil)
        allow(va_action).to receive(:act_hash).and_return({name: "send_approval_mail", value: "1", email_from: "1"})
        allow(act_on_change).to receive(:owner).and_return(User.first)
        approvals_list = []
        approvals_list << scoped_approvals_microservice_base_response(options: { approvable_id: act_on_change.id, approvable_type: act_on_change.class.name, member_id: 1 })
        approvals_list << scoped_approvals_microservice_base_response(options: { approvable_id: act_on_change.id, approvable_type: act_on_change.class.name, member_id: 2 })
        mocked_response_hash = scoped_approvals_create_workflow(list_response: approvals_list)
        allow_any_instance_of(Approvals::V1::Private::Client).to receive(:create_workflow_approvals).and_return(mocked_response_hash)
        expect_any_instance_of(::Approval::Workflow::BaseApprovalWorkflowHelper).to receive(:send_approval_mail).and_call_original
        expect_any_instance_of(::Approval::Workflow::ServiceWorkflowApprovalCreationHandler).to receive(:create_approvals).and_call_original
        va_action.send_approval_mail(act_on_change)
      end

      it '#case 10 : success flow with department head and reporting manager' do
        allow(va_action).to receive(:value).and_return([1, 2, -10])
        allow_any_instance_of(described_class).to receive(:lookup_data?).and_return(false)
        allow_any_instance_of(described_class).to receive(:handle_lookup_data).and_return(nil)
        allow(va_action).to receive(:act_hash).and_return({name: "send_approval_mail", value: "1", email_from: "1"})
        allow(act_on_change).to receive(:owner).and_return(User.first)
        approvals_list = []
        approvals_list << scoped_approvals_microservice_base_response(options: { approvable_id: act_on_change.id, approvable_type: act_on_change.class.name, member_id: 1 })
        approvals_list << scoped_approvals_microservice_base_response(options: { approvable_id: act_on_change.id, approvable_type: act_on_change.class.name, member_id: 2 })
        mocked_response_hash = scoped_approvals_create_workflow(list_response: approvals_list)
        allow_any_instance_of(Approvals::V1::Private::Client).to receive(:create_workflow_approvals).and_return(mocked_response_hash)
        expect_any_instance_of(::Approval::Workflow::BaseApprovalWorkflowHelper).to receive(:send_approval_mail).and_call_original
        expect_any_instance_of(::Approval::Workflow::ServiceWorkflowApprovalCreationHandler).to receive(:create_approvals).and_call_original
        va_action.send_approval_mail(act_on_change)
      end

      it 'updates approval status for change' do
        allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(false)
        allow(va_action).to receive(:value).and_return([1, 2, -3, 0])
        allow(va_action).to receive(:act_hash).and_return({name: "send_approval_mail", value: "1", email_from: "1"})
        approvals_list = []
        approvals_list << scoped_approvals_microservice_base_response(options: { approvable_id: act_on_change.id, approvable_type: act_on_change.class.name, member_id: 1, approval_level_status: 0 })
        mocked_response_hash = scoped_approvals_create_workflow(list_response: approvals_list)
        allow_any_instance_of(Approvals::V1::Private::Client).to receive(:create_workflow_approvals).and_return(mocked_response_hash)
        expect_any_instance_of(::Approval::Workflow::BaseApprovalWorkflowHelper).to receive(:send_approval_mail).and_call_original
        expect_any_instance_of(::Approval::Workflow::ServiceWorkflowApprovalCreationHandler).to receive(:create_approvals).and_call_original
        va_action.send_approval_mail(act_on_change)
        expect(act_on_change.approval_status).to eq(0)
      end
    end

    context 'base_approval_workflow_helper' do
      let(:base_instance) { ::Approval::Workflow::BaseApprovalWorkflowHelper.new(act_on: act_on, va_action: va_action, act_hash: {}) }

      before do
        allow(va_action).to receive(:value).and_return([1, 2, -3, 0])
      end

      it 'create_approvals unimplemented' do
        expect  do
          base_instance.filter_approvers( act_on, [])
        end.to raise_error(NotImplementedError)
      end
    end

    context 'workflow_handler_system_changes' do
      it 'system changes empty case' do
        instance = ::Approval::Handlers::Workflow::CreateApprovalsHandler
                     .new(params: { member_ids: [1, 3], system_changes: {} }, parent_obj: act_on, options: {}, client: ::Approvals::V1::Private::Client)
        request_params = instance.send(:request_params)
        expect(request_params).to be_a(Hash)
      end

      it 'uses approval_type from act_hash when present' do
        instance = ::Approval::Handlers::Workflow::CreateApprovalsHandler
                     .new(params: { member_ids: [1, 3], user_id: 1, act_hash: { approval_type: 2 }, system_changes: {} },
                          parent_obj: act_on, options: {}, client: ::Approvals::V1::Private::Client)
        request_params = instance.send(:request_params)
        expect(request_params[:approval_type]).to eq(2)
      end

      it 'defaults approval_type to 1 when act_hash does not have approval_type' do
        instance = ::Approval::Handlers::Workflow::CreateApprovalsHandler
                     .new(params: { member_ids: [1, 3], user_id: 1, act_hash: {}, system_changes: {} },
                          parent_obj: act_on, options: {}, client: ::Approvals::V1::Private::Client)
        request_params = instance.send(:request_params)
        expect(request_params[:approval_type]).to eq(1)
      end

      it 'defaults approval_type to 1 when act_hash has approval_type as empty string' do
        instance = ::Approval::Handlers::Workflow::CreateApprovalsHandler
                     .new(params: { member_ids: [1, 3], user_id: 1, act_hash: { approval_type: '' }, system_changes: {} },
                          parent_obj: act_on, options: {}, client: ::Approvals::V1::Private::Client)
        request_params = instance.send(:request_params)
        expect(request_params[:approval_type]).to eq(1)
      end

      it 'defaults approval_type to 1 when act_hash has approval_type as nil' do
        instance = ::Approval::Handlers::Workflow::CreateApprovalsHandler
                     .new(params: { member_ids: [1, 3], user_id: 1, act_hash: { approval_type: nil }, system_changes: {} },
                          parent_obj: act_on, options: {}, client: ::Approvals::V1::Private::Client)
        request_params = instance.send(:request_params)
        expect(request_params[:approval_type]).to eq(1)
      end

      it 'converts string approval_type to integer' do
        instance = ::Approval::Handlers::Workflow::CreateApprovalsHandler
                     .new(params: { member_ids: [1, 3], user_id: 1, act_hash: { approval_type: '2' }, system_changes: {} },
                          parent_obj: act_on, options: {}, client: ::Approvals::V1::Private::Client)
        request_params = instance.send(:request_params)
        expect(request_params[:approval_type]).to eq(2)
      end
    end

    context 'functional nodes util' do
      it 'finding next node' do
        instance = ::Approval::Handlers::Workflow::CreateApprovalsHandler
                     .new(params: { member_ids: [1, 3], system_changes: {} }, parent_obj: act_on, options: {}, client: ::Approvals::V1::Private::Client)
        request_params = instance.send(:request_params)
        expect(request_params).to be_a(Hash)
      end
    end

    context 'compute_action_changes when va rule is not present' do
      it 'compute_action_changes' do
        allow(va_action).to receive(:value).and_return([1, 2, -3, 0])
        allow(va_action).to receive(:external_attr).and_return({})
        instance = described_class.new(act_on: act_on, va_action: va_action, act_hash: {})
        action_changes = instance.send(:compute_action_changes, [User.first])
        expect(action_changes).to be_nil
      end
    end

    context 'parallel_approvals' do
      before_all do
        User.current = @account.users.first
        workflow_hash = {
        name: "#{Faker::Lorem.words(number: 2).join(' ')} #{SecureRandom.hex(4)}", description: '',
        status: Workflow::STATES[:active], position: 1, module_id: Workflow::WF_MODULES_LIST['ticket'], additional_config: { 1 => { c: '1', r: '1'}, 40001 => { c: '2', r: '1' }, 40002 => { c: '3', r: '1' } },
        events: [{
            wf_node: 1,
            data: {performer: {type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: [{name: 'service_request', value: 'create'}]},
            flow: { 1 => 40001, 40001 => 2 }, label: 'Service request is raised',
            nodes: [
              action_hash(40001, 'ticket', 'Send approval mail', 'send_approval_mail', Account.current.users.first.id.to_s)
            ]
          },
          {
            wf_node: 2,
            data: {performer: {type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: [{name: 'approval_status', from: '--', to: '--'}]},
            flow: { 2 => { 1 => 40002 } }, label: 'Approval',
            additional_config: { visible: 0, type: 1 },
            nodes: [
              action_hash(40002, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
            ]
          }]
        }
        @workflow = create_consolidated_workflow(workflow_hash)
      end

      it 'no approvers is present' do
        allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
        allow(va_action).to receive(:value).and_return('')
        allow(va_action).to receive(:act_hash).and_return({name: "send_approval_mail", value: "1", email_from: "1", group_name: 'Test Group'})
        va_action.send_approval_mail(act_on)
        expect(act_on.workflow_approval_info).to be_nil
      end

      it 'act_on is a SR' do
        allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
        allow(va_action).to receive(:external_attr).and_return({ rule: @workflow.events.last, action_node: @workflow.nodes.last })
        allow(va_action).to receive(:value).and_return('1,0')
        allow(va_action).to receive(:act_hash).and_return({name: 'send_approval_mail', value: '1', email_from: '1', group_name: 'Test Group'})
        allow_any_instance_of(::Approval::Workflow::ServiceWorkflowApprovalCreationHandler).to receive(:get_auto_approvers).and_return([-3])
        va_action.send_approval_mail(act_on)
        expect(act_on.workflow_approval_info).to be_present
        expect(act_on.workflow_approval_info[:approval_groups][0][:member_ids]).to eq([1])
        expect(act_on.workflow_approval_info[:approval_groups][0][:approval_group_name]).to eq('Test Group')
      end

      it 'no auto approvers available' do
        allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
        allow(va_action).to receive(:external_attr).and_return({ rule: @workflow.events.last, action_node: @workflow.nodes.last })
        allow(va_action).to receive(:value).and_return('1,2,-3,0')
        allow(va_action).to receive(:act_hash).and_return({name: 'send_approval_mail', value: '1', email_from: '1', default_template: '0'})
        va_action.send_approval_mail(act_on)
        expect(act_on.workflow_approval_info).to be_present
        expect(act_on.workflow_approval_info[:approval_groups][0][:member_ids]).to eq([1, 2])
        expect(act_on.workflow_approval_info[:approval_groups][0][:auto_approvers]).to be_nil
      end

      # it 'no rule available' do
      #   allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
      #   allow(va_action).to receive(:external_attr).and_return({})
      #   allow(va_action).to receive(:value).and_return('1,2,-3,0')
      #   allow(va_action).to receive(:act_hash).and_return({name: 'send_approval_mail', value: '1', email_from: '1'})
      #   approvals_list = []
      #   approvals_list << scoped_approvals_microservice_base_response(options: { approvable_id: act_on.id, approvable_type: act_on.class.name, member_id: 1, approval_level_status: 0 })
      #   mocked_response_hash = scoped_approvals_create_workflow(list_response: approvals_list)
      #   allow_any_instance_of(::Approval::Workflow::ServiceWorkflowApprovalCreationHandler).to receive(:get_auto_approvers).and_return([-3])
      #   va_action.send_approval_mail(act_on)
      # end

      # it 'next event not available' do
      #   allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
      #   allow(va_action).to receive(:value).and_return('1,2,-3,0')
      #   allow(rule).to receive(:next_event).and_return(nil)
      #   allow(va_action).to receive(:act_hash).and_return({name: 'send_approval_mail', value: '1', email_from: '1'})
      #   approvals_list = []
      #   approvals_list << scoped_approvals_microservice_base_response(options: { approvable_id: act_on.id, approvable_type: act_on.class.name, member_id: 1, approval_level_status: 0 })
      #   mocked_response_hash = scoped_approvals_create_workflow(list_response: approvals_list)
      #   allow_any_instance_of(::Approval::Workflow::ServiceWorkflowApprovalCreationHandler).to receive(:get_auto_approvers).and_return([-3])
      #   va_action.send_approval_mail(act_on)
      # end
    end
  end
end
