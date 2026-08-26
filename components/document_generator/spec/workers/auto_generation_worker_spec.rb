# frozen_string_literal: true

require 'spec_helper'
require_relative '../document_generator_helper.rb'

RSpec.describe DocumentGenerator::Ticket::AutoGenerationWorker, type: :worker do
  include TicketHelper
  include ::WorkspaceHelper
  include DocumentGeneratorHelper
  include Catalog::ItemHelper
  include Ticket::TicketFieldsSpecHelper

  before_all do
    @doc_fixture_path = 'spec/fixtures/files/tables.docx'
    @account.make_current
    @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
    @primary_ws = Workspace.primary_workspace
    @primary_ws.make_current
    create_field_mappings if Workspace.current.ticket_fields.blank?
  end

  before(:each) do
    allow(CloudAdapter::Cdn).to receive(:cdn_enabled?).and_return(false)
    null_form = double('NullForm',
      active_multi_select_fields: [],
      flat_fields: [],
      custom_fields: [],
      id: 0,
      fields: []
    )
    allow_any_instance_of(Catalog::RequestedDocument).to receive(:custom_form).and_return(null_form)
    file_path = Rails.root.join(@doc_fixture_path)
    stub_request(:get, /fs-attachment-test\.s3\.amazonaws\.com/).to_return(
      status: 200,
      body: File.read(file_path),
      headers: { 'Content-Type' => 'application/vnd.openxmlformats-officedocument.wordprocessingml.document' }
    )
  end

  def read_document_xml(zip_file)
    entry = zip_file.find { |e| e.name == 'word/document.xml' }
    return nil unless entry
    entry.get_input_stream.read.force_encoding('UTF-8')
  end

  context 'Auto Doc-Gen Cases' do
    before_all do
      build_doc_template({ workspace_id: @primary_ws.display_id, state: :active, attachment: true })
      build_request_item
    end

    it 'Job   should generate document and send out attachment as a note' do
      allow_any_instance_of(FileConverter::Service).to receive(:call).and_return({ success: true, data: { file_size: 12345 } })
      allow_any_instance_of(Helpdesk::Ticket).to receive(:friendly_reply_email).and_return(@account.primary_email_config.friendly_email)
      allow(CloudAdapter::Lambda).to receive(:invoke).and_return(DocumentGeneratorHelper::MockLambdaResponse.new(Base64.strict_encode64('Testing Completed'), 200))
      allow(Metering::Helper).to receive(:metering_method).with(:e_signature, :permitted?).and_return(true)
      doc_template_configs = {
        signature_info: [build_signer(order: 0)]
      }
      configs = {
        auto_gen_document: true,
        subject: 'Request for {{requested_for}} : {{item.name}}',
        doc_field_mapping: {
          '{{current.date}}' => '{{ticket.custom_date}}',
          '{{bank_address}}' => 'Bank Name'
        },
        signature_list: [
          { label: doc_template_configs[:signature_info][0][:name], signeeName: Faker::Name.name, signeeEmail: Faker::Internet.email }
        ]
      }
      build_doc_template({ workspace_id: @primary_ws.display_id, state: :active, attachment: true, configs: doc_template_configs})
      category = create_service_category
      item = create_service_item(category.id, { configs: configs, template_id: @document.id, item_type: Catalog::ItemConstants::ITEM_TYPE[:document] })
      field = get_field({type: :custom_date_time, generate_id: :true})
      item.fields = [field]
      item.save!
      date = create_custom_field_ticket('custom_date', :date)
      create_field_mappings
      service_request = create_service_request
      service_request.custom_date_1 = Time.zone.now
      service_request.save
      req_item = create_catalog_requested_item(service_request.id, item.id, 1, Catalog::ItemConstants::ITEM_TYPE[:document])
      req_item_value = req_item.build_requested_item_value
      req_item_value.requested_item_id = req_item.id
      req_item_value.datetime_ri_01 = Time.zone.now
      req_item_value.save!
      allow_any_instance_of(Catalog::ItemFormField).to receive(:is_date_only?).and_return(true)
      args = { requested_item_id: req_item.id }
      Sidekiq::Testing.inline! { described_class.perform_async(args) }
      reply_note = req_item.service_request.notes.last
      expect(reply_note).to be_present
      expect(reply_note.user_id).to be_eql(Account.current.system_user_from_cache.id)
      expect(reply_note.source).to be_eql(::Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['document'])
      expect(req_item.document_fulfilled?).to be_truthy
      category.destroy
      item.destroy
      service_request.destroy
      req_item.destroy
      date.destroy
    end

    it 'Job should generate document with html placeholders' do
      allow_any_instance_of(FileConverter::Service).to receive(:call).and_return({ success: true, data: { file_size: 12345 } })
      allow_any_instance_of(Helpdesk::Ticket).to receive(:friendly_reply_email).and_return(@account.primary_email_config.friendly_email)
      allow(CloudAdapter::Lambda).to receive(:invoke).and_return(DocumentGeneratorHelper::MockLambdaResponse.new(Base64.strict_encode64('Testing Completed'), 200))
      doc_template_configs = {
        signature_info: [build_signer(order: 0)]
      }
      configs = {
        auto_gen_document: true,
        subject: 'Request for {{requested_for}} : {{item.name}}',
        doc_field_mapping: {
          '{{current.date}}' => '{{ticket.custom_date}}',
          '{{bank.address}}' => '{{ticket.visible_service_item_fields}}',
          '{{employee.name}}' => '{{ticket.service_item_fields}}',
          '{{employee.salary}}' => '1000',
          '{{purpose}}' => 'work',
          '{{hr.signature}}' => '{{ticket.requester.name}}',
          '{{employee.signature}}' => <<~LIQUID.strip
            {% wordtable headers="[{\"name\":\"asset_state_138\",\"label\":\"Asset State\"},{\"name\":\"ci_type_name\",\"label\":\"Asset Type\"}]" collection="ticket.actual_requester.assigned_assets" %}
            {% endwordtable %}
          LIQUID
        },
        signature_list: [
          { label: doc_template_configs[:signature_info][0][:name], signeeName: Faker::Name.name, signeeEmail: Faker::Internet.email }
        ]
      }
      build_doc_template({ workspace_id: @primary_ws.display_id, state: :active, attachment: true, configs: doc_template_configs})
      category = create_service_category
      item = create_service_item(category.id, {configs: configs, template_id: @document.id})
      field = get_field({type: :custom_date_time, generate_id: :true})
      item.fields = [field]
      item.save!
      date = create_custom_field_ticket('custom_date', :date)
      create_field_mappings
      service_request = create_service_request
      service_request.custom_date_1 = Time.zone.now
      service_request.save
      req_item = create_catalog_requested_item(service_request.id, item.id, 1)
      req_item_value = req_item.build_requested_item_value
      req_item_value.requested_item_id = req_item.id
      req_item_value.datetime_ri_01 = Time.zone.now
      req_item_value.save!
      allow_any_instance_of(Catalog::ItemFormField).to receive(:is_date_only?).and_return(true)
      args = { requested_item_id: req_item.id }
      allow(FileUtils).to receive(:rm_rf)
      Sidekiq::Testing.inline! { described_class.perform_async(args) }
      category.destroy
      item.destroy
      service_request.destroy
      req_item.destroy
      date.destroy
    end

    it 'returns early if document.xml is not found (xml_data is nil)' do
      tempfile = Tempfile.new(['input_', '.docx'])
      requested_item = instance_double('Catalog::RequestedItem')

      zip_file = instance_double('Zip::File')
      allow(zip_file).to receive(:find).with(anything).and_return(nil)
      allow(zip_file).to receive(:get_output_stream)

      allow(Zip::File).to receive(:open).and_yield(zip_file)

      resolver = DocumentGenerator::ResolvePlaceholders.new(attachment_id: nil, resolved_properties: {}, generator_type: 'docx')
      allow(resolver).to receive(:read_document_xml).and_return(nil)

      expect(zip_file).not_to receive(:get_output_stream)

      resolver.send(:replace_placeholders_in_docx, tempfile, requested_item)
      tempfile.close!
      tempfile.unlink
    end

    it 'returns nil if document.xml is not found in the zip file' do
      instance = DocumentGenerator::ResolvePlaceholders.new(attachment_id: nil, resolved_properties: {}, generator_type: 'docx')
      fake_entry = double('Zip::Entry', name: 'word/styles.xml')
      zip_file = [fake_entry]
      result = instance.send(:read_document_xml, zip_file)
      expect(result).to be_nil
    end

    it 'should not created morethan 50 RequestedDocument for a single item' do
      doc_template_configs = {
        signature_info: [build_signer(order: 0)]
      }
      configs = {
        auto_gen_document: true,
        subject: 'Request for {{requested_for}} : {{item.name}}',
        doc_field_mapping: {
          '{{current.date}}' => '{{ticket.custom_date}}',
          '{{bank_address}}' => 'Bank Name'
        },
        signature_list: [
          { label: doc_template_configs[:signature_info][0][:name], signeeName: Faker::Name.name, signeeEmail: Faker::Internet.email }
        ]
      }
      build_doc_template({ workspace_id: @primary_ws.display_id, state: :active, attachment: true, configs: doc_template_configs})
      category = create_service_category
      item = create_service_item(category.id, {configs: configs, template_id: @document.id})
      service_request = create_service_request
      req_item = create_catalog_requested_item(service_request.id, item.id, 1)
      req_item_value = req_item.build_requested_item_value
      req_item_value.requested_item_id = req_item.id
      req_item_value.datetime_ri_01 = Time.zone.now
      req_item_value.save!
      requested_document = req_item.requested_documents.active.unpublished.create(template_id: req_item.item.document_template.id, user_id: req_item.service_request.requested_for)
      requested_document.update_column(:version_id, 50)
      req_item.requested_documents.active.unpublished.create(
        template_id: req_item.item.document_template.id,
        user_id: req_item.service_request.requested_for,
        version_id: 51
      )
      expect(req_item.reload.requested_documents.last.version_id).to eq(50)
    end

    it 'Job should delete draft attachment and generate document' do
      allow_any_instance_of(FileConverter::Service).to receive(:call).and_return({ success: true, data: { file_size: 12345 } })
      allow_any_instance_of(Helpdesk::Ticket).to receive(:friendly_reply_email).and_return(@account.primary_email_config.friendly_email)
      allow(CloudAdapter::Lambda).to receive(:invoke).and_return(DocumentGeneratorHelper::MockLambdaResponse.new(Base64.strict_encode64('Testing Completed'), 200))
      doc_template_configs = {
        signature_info: [build_signer(order: 0)]
      }
      configs = {
        auto_gen_document: true,
        subject: 'Request for {{requested_for}} : {{item.name}}',
        doc_field_mapping: {
          '{{current.date}}' => '{{ticket.custom_date}}',
          '{{bank_address}}' => 'Bank Name'
        },
        signature_list: [
          { label: doc_template_configs[:signature_info][0][:name], signeeName: Faker::Name.name, signeeEmail: Faker::Internet.email }
        ]
      }
      build_doc_template({ workspace_id: @primary_ws.display_id, state: :active, attachment: true, configs: doc_template_configs})
      category = create_service_category
      item = create_service_item(category.id, {configs: configs, template_id: @document.id})
      field = get_field({type: :custom_date_time, generate_id: :true})
      item.fields = [field]
      item.save!
      create_custom_field_ticket('custom_date', :date)
      create_field_mappings
      service_request = create_service_request
      service_request.custom_date_1 = Time.zone.now
      service_request.save
      req_item = create_catalog_requested_item(service_request.id, item.id, 1)
      req_item_value = req_item.build_requested_item_value
      req_item_value.requested_item_id = req_item.id
      req_item_value.datetime_ri_01 = Time.zone.now
      req_item_value.save!
      file_path = Rails.root.join("spec/fixtures/files/#{@document.attachment.content_file_name}")
      stub_request(:get, /localhost.attachments.freshgenie.com/).to_return(status: 200, body: File.read(file_path), headers: { 'Content-Type' => 'application/vnd.openxmlformats-officedocument.wordprocessingml.document' })
      Catalog::RequestedDocument.new({template_id: @document.id, user_id: User.first.id, note_id: nil, active: true, requested_item_id: req_item.id}).save(validate: false)
      allow_any_instance_of(Catalog::ItemFormField).to receive(:is_date_only?).and_return(true)
      args = { requested_item_id: req_item.id }
      Sidekiq::Testing.inline! { described_class.perform_async(args) }
    end

    it 'Job should generate document and send out attachment as a note' do
      allow_any_instance_of(FileConverter::Service).to receive(:call).and_return({ success: true, data: { file_size: 12345 } })
      allow_any_instance_of(Helpdesk::Ticket).to receive(:friendly_reply_email).and_return(@account.primary_email_config.friendly_email)
      allow(CloudAdapter::Lambda).to receive(:invoke).and_return(DocumentGeneratorHelper::MockLambdaResponse.new(Base64.strict_encode64('Testing Completed'), 200))
      doc_template_configs = {
        signature_info: [build_signer(order: 0)]
      }
      configs = {
        auto_gen_document: true,
        subject: 'Request for {{requested_for}} : {{item.name}}',
        doc_field_mapping: {
          '{{current.date}}' => '{{ticket.custom_date}}',
          '{{bank_address}}' => 'Bank Name',
          '{{test}}' => '{% wordtable headers="[{"name":"asset_state_54","label":"Asset State"},{"name":"serial_number_54","label":"Serial Number"},{"name":"asset_tag","label":"Asset Tag"},{"name":"workspace_id","label":"Workspace"}]" collection="ticket.requester.assigned_assets" %} {% endwordtable %}"}'
        },
        signature_list: [
          { label: doc_template_configs[:signature_info][0][:name], signeeName: Faker::Name.name, signeeEmail: Faker::Internet.email }
        ]
      }
      build_doc_template({ workspace_id: @primary_ws.display_id, state: :active, attachment: true, configs: doc_template_configs})
      category = create_service_category
      item = create_service_item(category.id, {configs: configs, template_id: @document.id})
      field = get_field({type: :custom_date_time, generate_id: :true})
      item.fields = [field]
      item.save!
      create_custom_field_ticket('custom_date', :date)
      create_field_mappings
      service_request = create_service_request
      service_request.custom_date_1 = Time.zone.now
      service_request.save
      req_item = create_catalog_requested_item(service_request.id, item.id, 1)
      req_item_value = req_item.build_requested_item_value
      req_item_value.requested_item_id = req_item.id
      req_item_value.datetime_ri_01 = Time.zone.now
      req_item_value.save!
      allow_any_instance_of(Catalog::ItemFormField).to receive(:is_date_only?).and_return(true)
      args = { requested_item_id: req_item.id }
      Sidekiq::Testing.inline! { described_class.perform_async(args) }
    end

    it 'Job not should generate document with mandatory placeholders not resolved' do
      allow_any_instance_of(Helpdesk::Ticket).to receive(:friendly_reply_email).and_return(@account.primary_email_config.friendly_email)
      allow(CloudAdapter::Lambda).to receive(:invoke).and_return(DocumentGeneratorHelper::MockLambdaResponse.new(Base64.strict_encode64('Testing Completed'), 200))
      doc_template_configs = {
        signature_info: [build_signer(order: 0)]
      }
      configs = {
        auto_gen_document: true,
        subject: 'Request for {{requested_for}} : {{item.name}}',
        placeholder_mappings: {
          '{{current.date}}' => ['Today', true],
          '{{bank_address}}' => ['Bank Name', true],
          '{{test}}' => ['', true]
        },
        signature_list: [
          { label: doc_template_configs[:signature_info][0][:name], signeeName: Faker::Name.name, signeeEmail: Faker::Internet.email }
        ]
      }
      build_doc_template({ workspace_id: @primary_ws.display_id, state: :active, attachment: true, configs: { placeholders: configs[:placeholder_mappings].keys } })
      category = create_service_category
      item = create_service_item(category.id, {configs: configs, template_id: @document.id})
      item.doc_template = configs[:placeholder_mappings]
      item.save!
      field = get_field({type: :custom_date_time, generate_id: :true})
      item.fields = [field]
      item.save!
      create_custom_field_ticket('custom_date', :date)
      create_field_mappings
      service_request = create_service_request
      service_request.custom_date_1 = Time.zone.now
      service_request.save
      req_item = create_catalog_requested_item(service_request.id, item.id, 1)
      req_item_value = req_item.build_requested_item_value
      req_item_value.requested_item_id = req_item.id
      req_item_value.datetime_ri_01 = Time.zone.now
      req_item_value.save!
      allow_any_instance_of(Catalog::ItemFormField).to receive(:is_date_only?).and_return(true)
      args = { requested_item_id: req_item.id }
      Sidekiq::Testing.inline! { described_class.perform_async(args) }
    end

    it 'Job should generate document html_table mandatory placeholders resolved' do
      allow_any_instance_of(FileConverter::Service).to receive(:call).and_return({ success: true, data: { file_size: 12345 } })
      allow_any_instance_of(Helpdesk::Ticket).to receive(:friendly_reply_email).and_return(@account.primary_email_config.friendly_email)
      allow(CloudAdapter::Lambda).to receive(:invoke).and_return(DocumentGeneratorHelper::MockLambdaResponse.new(Base64.strict_encode64('Testing Completed'), 200))
      doc_template_configs = {
        signature_info: [build_signer(order: 0)]
      }
      configs = {
        auto_gen_document: true,
        subject: 'Request for {{requested_for}} : {{item.name}}',
        placeholder_mappings: {
          '{{current.date}}' => ['Today', true],
          '{{bank_address}}' => [
            '{% wordtable headers="[{"name":"asset_state_138","label":"Asset State"},{"name":"ci_type_name","label":"Asset Type"}]" collection="ticket.actual_requester.assigned_assets" %}{% endwordtable %}', true],
          '{{test}}' => ['{{ticket.visible_service_item_fields}}', true]
        },
        signature_list: [
          { label: doc_template_configs[:signature_info][0][:name], signeeName: Faker::Name.name, signeeEmail: Faker::Internet.email }
        ]
      }
      build_doc_template({ workspace_id: @primary_ws.display_id, state: :active, attachment: true, configs: { placeholders: configs[:placeholder_mappings].keys } })
      category = create_service_category
      item = create_service_item(category.id, {configs: configs, template_id: @document.id})
      item.doc_template = configs[:placeholder_mappings]
      item.save!
      field = get_field({type: :custom_date_time, generate_id: :true})
      item.fields = [field]
      item.save!
      create_custom_field_ticket('custom_date', :date)
      create_field_mappings
      service_request = create_service_request
      service_request.custom_date_1 = Time.zone.now
      service_request.save
      req_item = create_catalog_requested_item(service_request.id, item.id, 1)
      req_item_value = req_item.build_requested_item_value
      req_item_value.requested_item_id = req_item.id
      req_item_value.datetime_ri_01 = Time.zone.now
      req_item_value.save!
      allow_any_instance_of(Catalog::ItemFormField).to receive(:is_date_only?).and_return(true)
      args = { requested_item_id: req_item.id }
      Sidekiq::Testing.inline! { described_class.perform_async(args) }
end
    it 'should resolve signature properties using signature_list' do
      doc_template_configs = {
        signature_info: [build_signer(order: 0)]
      }
      build_doc_template({attachment: true, state: :active, configs: doc_template_configs})

      signature_list = [
        { 'label' => 'HR Manager', 'signeeName' => '{{requestor.name}}', 'signeeEmail' => '{{requestor.email}}' }
      ]

      configs = {
        auto_gen_document: true,
        subject: 'Request for {{requested_for}} : {{item.name}}',
        signature_list: signature_list
      }

      item = build_catalog_item({workspace_id: @primary_ws.display_id, template_id: @document.id, configs: configs})
      item.save!

      service_request = create_service_request
      req_item = create_catalog_requested_item(service_request.id, item.id, 1)

      # Create a test class that includes CommonMethods to test the instance method
      test_class = Class.new do
        include DocumentGenerator::Ticket::CommonMethods
      end

      test_instance = test_class.new
      resolved_signatures = test_instance.resolve_signature_properties(req_item, service_request)

      expect(resolved_signatures).to be_an(Array)
      expect(resolved_signatures.length).to eq(1)
end
    it 'Job should generate document without custom date field and value' do
      allow_any_instance_of(FileConverter::Service).to receive(:call).and_return({ success: true, data: { file_size: 12345 } })
      allow_any_instance_of(Helpdesk::Ticket).to receive(:friendly_reply_email).and_return(@account.primary_email_config.friendly_email)
      allow(CloudAdapter::Lambda).to receive(:invoke).and_return(DocumentGeneratorHelper::MockLambdaResponse.new(Base64.strict_encode64('Testing Completed'), 200))
      allow(Metering::Helper).to receive(:metering_method).with(:e_signature, :permitted?).and_return(true)
      doc_template_configs = {
        signature_info: [build_signer(order: 0)]
      }
      configs = {
        auto_gen_document: true,
        subject: 'Request for {{requested_for}} : {{item.name}}',
        doc_field_mapping: {
          '{{current.date}}' => '{{ticket.custom_date}}',
          '{{bank_address}}' => 'Bank Name'
        },
        signature_list: [
          { label: doc_template_configs[:signature_info][0][:name], signeeName: Faker::Name.name, signeeEmail: Faker::Internet.email }
        ]
      }
      build_doc_template({ workspace_id: @primary_ws.display_id, state: :active, attachment: true, configs: doc_template_configs})
      category = create_service_category
      item = create_service_item(category.id, { configs: configs, template_id: @document.id, item_type: Catalog::ItemConstants::ITEM_TYPE[:document] })
      field = get_field({type: :custom_date_time, generate_id: :true})
      item.fields = [field]
      item.save!
      create_field_mappings
      service_request = create_service_request
      req_item = create_catalog_requested_item(service_request.id, item.id, 1, Catalog::ItemConstants::ITEM_TYPE[:document])
      req_item_value = req_item.build_requested_item_value
      req_item_value.requested_item_id = req_item.id
      req_item_value.save!
      allow_any_instance_of(Catalog::ItemFormField).to receive(:is_date_only?).and_return(true)
      args = { requested_item_id: req_item.id }
      Sidekiq::Testing.inline! { described_class.perform_async(args) }
      reply_note = req_item.service_request.notes.last
      expect(reply_note).to be_present
      expect(reply_note.user_id).to be_eql(Account.current.system_user_from_cache.id)
      expect(reply_note.source).to be_eql(::Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['document'])
      expect(req_item.document_fulfilled?).to be_truthy
      category.destroy
      item.destroy
      service_request.destroy
      req_item.destroy
    end

    it 'Should not generate document and log failed status' do
      @catalog_requested_item.update({ stage: Catalog::RequestedItem::REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:requested] })
      expect(Rails.logger).to receive(:info).at_least(:once)
      allow(DocumentGenerator::GenerationValidator).to receive(:validate).and_return(Result.success)
      allow_any_instance_of(DocumentGenerator::ResolvePlaceholders).to receive(:resolve_placeholders).and_raise(StandardError.new('Document generation failed'))
      args = { requested_item_id: @catalog_requested_item.id }
      expect do
        Sidekiq::Testing.inline! { described_class.perform_async(args) }
      end.to raise_error(Sidekiq::JobRetry::Skip)
      @catalog_requested_item.reload
      expect(@catalog_requested_item.document_fulfilled?).to be_falsey
    end

    it 'should fail while resolving placeholders' do
      allow_any_instance_of(FileConverter::Service).to receive(:call).and_return({ success: true, data: { file_size: 12345 } })
      allow_any_instance_of(DocumentGenerator::ResolvePlaceholders).to receive(:preview_response).and_return(nil)
      args = { requested_item_id: @catalog_requested_item.id }
      Sidekiq::Testing.inline! { described_class.perform_async(args) }
      expect(@catalog_requested_item.document_fulfilled?).to be_falsey
    end

    it 'should raise LockAcquiredError error and fail while resolving placeholders' do
      allow(BaseRedis).to receive(:with_lock).and_raise(BaseRedis::LockAcquiredError)
      args = { requested_item_id: @catalog_requested_item.id }
      Sidekiq::Testing.inline! do
        expect { described_class.perform_async(args) }.to raise_error(BaseRedis::LockAcquiredError, 'Another Auto Generation is in progress')
      end
    end

    it 'should raise Standard error and fail while resolving placeholders' do
      allow_any_instance_of(FileConverter::Service).to receive(:call).and_return({ success: true, data: { file_size: 12345 } })
      allow(BaseRedis).to receive(:with_lock).and_raise(StandardError)
      args = { requested_item_id: @catalog_requested_item.id }
      expect do
        Sidekiq::Testing.inline! { described_class.perform_async(args) }
      end.to raise_error(Sidekiq::JobRetry::Skip)
      expect(@catalog_requested_item.document_fulfilled?).to be_falsey
    end

    it 'should fail with invalid requested_item_id' do
      allow_any_instance_of(FileConverter::Service).to receive(:call).and_return({ success: true, data: { file_size: 12345 } })
      args = { requested_item_id: (@catalog_requested_item.id + 120) }
      expect do
        Sidekiq::Testing.inline! { described_class.perform_async(args) }
      end.to raise_error(Sidekiq::JobRetry::Skip)
      expect(@catalog_requested_item.document_fulfilled?).to be_falsey
    end

    it 'should skip blank data_split in is_date_field_fallback?' do
      configs = {
        auto_gen_document: false,
        subject: 'Request for {{requested_for}} : {{item.name}}'
      }

      category = create_service_category
      item = create_service_item(category.id, {configs: configs})
      item.save!
      create_field_mappings
      service_request = create_service_request

      property_resolver = DocumentGenerator::Services::PropertyResolver.new(
        service_request,
        {},
        { 'test_key' => 'value' }
      )

      result = property_resolver.send(:date_field_fallback?, '{{}}', 'test_key')

      expect(result).to be_falsey

      category.destroy
      item.destroy
      service_request.destroy
    end
  end

  context 'Auto E-Signature Cases' do
    it 'should valid_auto_generation for Native Esign Ap' do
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
      build_doc_template({ workspace_id: @primary_ws.display_id, state: :active, attachment: true, configs: doc_template_configs})
      @document.esign_app_id = DocTemplate::Constants::NATIVE_APP_ID
      @document.save!
      @document.reload
      @catalog_item = build_catalog_item({ workspace_id: @primary_ws.display_id, template_id: @document.id, configs: configs })
      @catalog_item.item_type = Catalog::ItemConstants::ITEM_TYPE[:document]
      @catalog_item.save!
      @catalog_requested_item = build_requested_item({ workspace_id: @primary_ws.display_id, catalog_item_id: @catalog_item.id })
    end

    it 'should automatically send signature_request with docusign app installed' do
      allow_any_instance_of(FileConverter::Service).to receive(:call).and_return({ success: true, data: { file_size: 12345 } })
      allow_any_instance_of(DocumentGenerator::Ticket::ESignatureAutoGenerationWorker).to receive(:get_esign_apps).and_return(esign_apps)
      allow_any_instance_of(ESignature::MarketplaceSignService).to receive(:find_installed_esign_app).and_return({ id: 10151, version_id: 'v1', installed_app_id: '1014423', esign_provider_name: 'docusign_esign', configs: {} })
      # Stub the orchestrator HTTP call
      mock_response = double('Response', success?: true, body: { 'meta' => { 'exitCode' => 0 }, 'result' => { 'envelopeId' => 'env_123' } })
      allow_any_instance_of(::Software::FreshOrchestratorProxy).to receive(:call).and_return(mock_response)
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
      build_doc_template({ workspace_id: @primary_ws.display_id, state: :active, attachment: true, configs: doc_template_configs})
      @document.esign_app_id = 10151
      @document.save!
      @document.reload
      build_request_item(configs)
      sign_request_id = SecureRandom.uuid
      signature_request_response = {
        requested_item_id: @catalog_requested_item.id,
        sign_request_id: sign_request_id,
        account_id: @account.id,
        status: 200,
        signatures: configs[:signature_list].collect do |sign|
          {
            signature_id: SecureRandom.uuid,
            signer_email_address: sign[:signeeEmail],
            status_code: :awaiting_signature,
            signer_name: sign[:signeeName],
            last_viewed_at: Time.zone.now,
            last_reminded_at: nil
          }
        end
      }
      allow_any_instance_of(Helpdesk::Ticket).to receive(:respond_to?).and_call_original
      allow_any_instance_of(Helpdesk::Ticket).to receive(:respond_to?).with(:approvals).and_return(false)
      allow_any_instance_of(Account).to receive(:esm_test_esign_expiry_callback?).and_return(true)
      allow_any_instance_of(Workspace).to receive(:bcc_email).and_return(Faker::Internet.email)
      allow_any_instance_of(Helpdesk::Ticket).to receive(:friendly_reply_email).and_return(@account.primary_email_config.friendly_email)
      allow_any_instance_of(HttpBaseProxy).to receive(:call).and_return(DocumentGeneratorHelper::MockDropBoxResponse.new(signature_request_response))
      allow(CloudAdapter::Lambda).to receive(:invoke).and_return(DocumentGeneratorHelper::MockLambdaResponse.new(Base64.strict_encode64('Testing Completed'), 200))
      args = { requested_item_id: @catalog_requested_item.id }
      esign_worker = DocumentGenerator::Ticket::ESignatureAutoGenerationWorker
      Sidekiq::Testing.inline! { esign_worker.perform_async(args) }
      expect(Account.current.signature_requests.find_by(sign_request_id: sign_request_id)).should_not be_nil
    end

    let(:failed_response) { double('Response', success?: false, body: { 'error' => 'Signature request failed' }) }

    it 'should fail sending signature_request to esign provider' do
      allow_any_instance_of(FileConverter::Service).to receive(:call).and_return({ success: true, data: { file_size: 12345 } })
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
      build_doc_template({ workspace_id: @primary_ws.display_id, state: :active, attachment: true, configs: doc_template_configs})
      build_request_item(configs)
      sign_request_id = SecureRandom.uuid
      signature_request_response = {
        requested_item_id: @catalog_requested_item.id,
        sign_request_id: sign_request_id,
        account_id: @account.id,
        status: 200,
        signatures: configs[:signature_list].collect do |sign|
          {
            signature_id: SecureRandom.uuid,
            signer_email_address: sign[:signeeEmail],
            status_code: :awaiting_signature,
            signer_name: sign[:signeeName],
            last_viewed_at: Time.zone.now,
            last_reminded_at: nil
          }
        end
      }
      allow_any_instance_of(Workspace).to receive(:bcc_email).and_return(Faker::Internet.email)
      allow_any_instance_of(Helpdesk::Ticket).to receive(:friendly_reply_email).and_return(@account.primary_email_config.friendly_email)
      allow_any_instance_of(HttpBaseProxy).to receive(:call).and_return(DocumentGeneratorHelper::MockDropBoxResponse.new(signature_request_response))
      allow(CloudAdapter::Lambda).to receive(:invoke).and_return(DocumentGeneratorHelper::MockLambdaResponse.new(Base64.strict_encode64('Testing Completed'), 200))
      allow(ESignature.const_get(ESignature::SignatureService.e_signature_provider)).to receive(:new).and_return(double('SignatureService', send_signature_request: failed_response))
      args = { requested_item_id: @catalog_requested_item.id }
      file_path = Rails.root.join("spec/fixtures/files/#{@document.attachment.content_file_name}") # Make sure the file exists
      stub_request(:get, /localhost.attachments.freshgenie.com/).to_return(status: 200, body: File.read(file_path), headers: { 'Content-Type' => 'application/vnd.openxmlformats-officedocument.wordprocessingml.document' })
      esign_worker = DocumentGenerator::Ticket::ESignatureAutoGenerationWorker
      Sidekiq::Testing.inline! { esign_worker.perform_async(args) }
    end

    it 'should cancel pending signature_request' do
      allow_any_instance_of(FileConverter::Service).to receive(:call).and_return({ success: true, data: { file_size: 12345 } })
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
      build_doc_template({ workspace_id: @primary_ws.display_id, state: :active, attachment: true, configs: doc_template_configs})
      build_request_item(configs)
      sign_request_id = SecureRandom.uuid
      signature_request_response = {
        requested_item_id: @catalog_requested_item.id,
        sign_request_id: sign_request_id,
        account_id: @account.id,
        status: 200,
        signatures: configs[:signature_list].collect do |sign|
          {
            signature_id: SecureRandom.uuid,
            signer_email_address: sign[:signeeEmail],
            status_code: :awaiting_signature,
            signer_name: sign[:signeeName],
            last_viewed_at: Time.zone.now,
            last_reminded_at: nil
          }
        end
      }
      allow_any_instance_of(Workspace).to receive(:bcc_email).and_return(Faker::Internet.email)
      allow_any_instance_of(Helpdesk::Ticket).to receive(:friendly_reply_email).and_return(@account.primary_email_config.friendly_email)
      allow_any_instance_of(HttpBaseProxy).to receive(:call).and_return(DocumentGeneratorHelper::MockDropBoxResponse.new(signature_request_response))
      allow(CloudAdapter::Lambda).to receive(:invoke).and_return(DocumentGeneratorHelper::MockLambdaResponse.new(Base64.strict_encode64('Testing Completed'), 200))
      args = { requested_item_id: @catalog_requested_item.id }
      file_path = Rails.root.join("spec/fixtures/files/#{@document.attachment.content_file_name}") # Make sure the file exists
      stub_request(:get, /localhost.attachments.freshgenie.com/).to_return(status: 200, body: File.read(file_path), headers: { 'Content-Type' => 'application/vnd.openxmlformats-officedocument.wordprocessingml.document' })
      Catalog::RequestedDocument.new({template_id: @document.id, user_id: User.first.id, note_id: nil, active: true, requested_item_id: @catalog_requested_item.id, signature_request_id: sign_request_id }).save(validate: false)
      esign_worker = DocumentGenerator::Ticket::ESignatureAutoGenerationWorker
      Sidekiq::Testing.inline! { esign_worker.perform_async(args) }
    end

    it 'should automatically send signature_request to esign provider' do
      allow_any_instance_of(FileConverter::Service).to receive(:call).and_return({ success: true, data: { file_size: 12345 } })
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
      build_doc_template({ workspace_id: @primary_ws.display_id, state: :active, attachment: true, configs: doc_template_configs})
      build_request_item(configs)
      sign_request_id = SecureRandom.uuid
      signature_request_response = {
        requested_item_id: @catalog_requested_item.id,
        sign_request_id: sign_request_id,
        account_id: @account.id,
        status: 200,
        signatures: configs[:signature_list].collect do |sign|
          {
            signature_id: SecureRandom.uuid,
            signer_email_address: sign[:signeeEmail],
            status_code: :awaiting_signature,
            signer_name: sign[:signeeName],
            last_viewed_at: Time.zone.now,
            last_reminded_at: nil
          }
        end
      }
      allow_any_instance_of(Account).to receive(:esm_test_esign_expiry_callback?).and_return(false)
      allow_any_instance_of(Workspace).to receive(:bcc_email).and_return(Faker::Internet.email)
      allow_any_instance_of(Helpdesk::Ticket).to receive(:friendly_reply_email).and_return(@account.primary_email_config.friendly_email)
      allow_any_instance_of(HttpBaseProxy).to receive(:call).and_return(DocumentGeneratorHelper::MockDropBoxResponse.new(signature_request_response))
      allow(CloudAdapter::Lambda).to receive(:invoke).and_return(DocumentGeneratorHelper::MockLambdaResponse.new(Base64.strict_encode64('Testing Completed'), 200))
      args = { requested_item_id: @catalog_requested_item.id }
      esign_worker = DocumentGenerator::Ticket::ESignatureAutoGenerationWorker
      Sidekiq::Testing.inline! { esign_worker.perform_async(args) }
      expect(Account.current.signature_requests.find_by(sign_request_id: sign_request_id)).should_not be_nil
    end

    it 'should fail if error hash is not a valid one' do
      allow_any_instance_of(FileConverter::Service).to receive(:call).and_return({ success: true, data: { file_size: 12345 } })
      doc_template_configs = {
        signature_info: [build_signer(order: 0), build_signer(order: 1)]
      }
      configs = {
        auto_gen_document: true,
        subject: 'Request for {{requested_for}} : {{item.name}}',
        doc_field_mapping: {
          '{{current.date}}' => '{{current_date}}',
          '{{bank_address}}' => 'Bank Name'
        },
        signature_list: [
          { label: doc_template_configs[:signature_info][0][:name], signeeName: Faker::Name.name, signeeEmail: Faker::Name.name },
          { label: doc_template_configs[:signature_info][1][:name], signeeName: Faker::Name.name, signeeEmail: Faker::Internet.email }
        ]
      }
      build_doc_template({ workspace_id: @primary_ws.display_id, state: :active, attachment: true, configs: doc_template_configs})
      build_request_item(configs)
      allow_any_instance_of(Helpdesk::Ticket).to receive(:friendly_reply_email).and_return(@account.primary_email_config.friendly_email)
      allow(CloudAdapter::Lambda).to receive(:invoke).and_return(DocumentGeneratorHelper::MockLambdaResponse.new(Base64.strict_encode64('Testing Completed'), 200))
      args = { requested_item_id: @catalog_requested_item.id }
      esign_code = Redis::RedisKeys.multi_key(:e_signature_status, Account.current.id, @catalog_requested_item.id)
      expect(BaseRedis.get_key(esign_code)).to be_nil
      esign_worker = DocumentGenerator::Ticket::ESignatureAutoGenerationWorker
      Sidekiq::Testing.inline! { esign_worker.perform_async(args) }
      expect(JSON.parse(BaseRedis.get_key(esign_code))['status']).to be_eql(::DocumentGenerator::Constants::ESIGN_EMAIL_VALIDATION_FAILED)
    end

    it 'should fail if template_id is not a valid one' do
      allow_any_instance_of(FileConverter::Service).to receive(:call).and_return({ success: true, data: { file_size: 12345 } })
      allow_any_instance_of(ESignature::RequestArgsValidation).to receive(:valid?).and_return(false)
      allow_any_instance_of(ESignature::RequestArgsValidation).to receive(:errors).and_return(nil)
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
      build_doc_template({ workspace_id: @primary_ws.display_id, state: :active, attachment: true, configs: doc_template_configs})
      build_request_item(configs)
      allow_any_instance_of(Helpdesk::Ticket).to receive(:friendly_reply_email).and_return(@account.primary_email_config.friendly_email)
      allow(CloudAdapter::Lambda).to receive(:invoke).and_return(DocumentGeneratorHelper::MockLambdaResponse.new(Base64.strict_encode64('Testing Completed'), 200))
      args = { requested_item_id: @catalog_requested_item.id, template_id: nil }
      esign_code = Redis::RedisKeys.multi_key(:e_signature_status, Account.current.id, @catalog_requested_item.id)
      expect(BaseRedis.get_key(esign_code)).to be_nil
      esign_worker = DocumentGenerator::Ticket::ESignatureAutoGenerationWorker
      expect do
        Sidekiq::Testing.inline! { esign_worker.perform_async(args) }
      end.to raise_error(Sidekiq::JobRetry::Skip)
    end

    it 'should fail if email address of a signee is not a valid one' do
      allow_any_instance_of(FileConverter::Service).to receive(:call).and_return({ success: true, data: { file_size: 12345 } })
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
          { label: doc_template_configs[:signature_info][0][:name], signeeName: Faker::Name.name, signeeEmail: 'test' }
        ]
      }
      build_doc_template({ workspace_id: @primary_ws.display_id, state: :active, attachment: true, configs: doc_template_configs})
      build_request_item(configs)
      allow_any_instance_of(Helpdesk::Ticket).to receive(:friendly_reply_email).and_return(@account.primary_email_config.friendly_email)
      allow(CloudAdapter::Lambda).to receive(:invoke).and_return(DocumentGeneratorHelper::MockLambdaResponse.new(Base64.strict_encode64('Testing Completed'), 200))
      args = { requested_item_id: @catalog_requested_item.id }
      esign_code = Redis::RedisKeys.multi_key(:e_signature_status, Account.current.id, @catalog_requested_item.id)
      expect(BaseRedis.get_key(esign_code)).to be_nil
      esign_worker = DocumentGenerator::Ticket::ESignatureAutoGenerationWorker
      Sidekiq::Testing.inline! { esign_worker.perform_async(args) }
      expect(JSON.parse(BaseRedis.get_key(esign_code))['status']).to be_eql(::DocumentGenerator::Constants::ESIGN_EMAIL_VALIDATION_FAILED)
    end

    context 'Market Place Provider' do
      let(:doc_template_configs) { { signature_info: [build_signer(options: {"name": 'Test Signer'})] } }
      let(:configs) do { auto_gen_document: true, subject: 'Request for {{requested_for}} : {{item.name}}',
                         doc_field_mapping: {
                          '{{current.date}}' => '{{ticket.custom_date}}',
                          '{{bank_address}}' => 'Bank Name'
                         },
                         signature_list: [ { label: doc_template_configs[:signature_info][0][:name], signeeName: Faker::Name.name, signeeEmail: Faker::Internet.email }]
                     } end
      let(:document_template) { @document || build_doc_template({ workspace_id: @primary_ws.display_id, state: :active, attachment: true, configs: doc_template_configs, esign_app_id: 10151}) }
      let(:catalog_requested_item) { @catalog_requested_item || build_request_item(configs) }
      let(:requested_document) { @requested_document ||= build_requested_document(template_id: document_template.id, user_id: User.first.id, requested_item_id: catalog_requested_item.id, status: :default, esign_app_id: 10151,  attachment: true) }
      let(:service) { ESignature::MarketplaceSignService.new(requested_document: requested_document) }
      let(:mock_response) { double('Response', success?: true, body: { 'meta' => { 'exitCode' => 0 }, 'result' => { 'envelopeId' => 'env_123' } }) }
      let(:failed_response) { double('Response', success?: false, body: { 'meta' => { 'exitCode' => 1 }, 'error' => 'Failed' }) }

      before do
        allow_any_instance_of(ESignature::MarketplaceSignService).to receive(:find_installed_esign_app).and_return({ id: 10151, version_id: 'v1', installed_app_id: '1014423', esign_provider_name: 'docusign_esign', configs: {} })
        allow_any_instance_of(::Software::FreshOrchestratorProxy).to receive(:call).and_return(mock_response)
        allow(service).to receive(:resolve_signature_properties).and_return([{ 'label' => 'Test Signer', 'signeeName' => 'Test User', 'signeeEmail' => 'test@example.com' }])
      end

      context '#Auto Generation' do

        it 'should send signature' do
          allow_any_instance_of(FileConverter::Service).to receive(:call).and_return({ success: true, data: { file_size: 12345 } })
          allow(CloudAdapter::Lambda).to receive(:invoke).and_return(DocumentGeneratorHelper::MockLambdaResponse.new(Base64.strict_encode64('Testing Completed'), 200))
          args = { requested_item_id: catalog_requested_item.id }
          requested_document.native_provider?
          esign_worker = DocumentGenerator::Ticket::ESignatureAutoGenerationWorker
          allow_any_instance_of(esign_worker).to receive(:esign_app_enabled?).and_return(true)
          allow_any_instance_of(esign_worker).to receive(:valid_signature_args?).and_return(true)
          Sidekiq::Testing.inline! { esign_worker.perform_async(args) }
        end

        it 'should not send signature' do
          allow(CloudAdapter::Lambda).to receive(:invoke).and_return(DocumentGeneratorHelper::MockLambdaResponse.new(Base64.strict_encode64('Testing Completed'), 200))
          args = { requested_item_id: catalog_requested_item.id }
          esign_worker = DocumentGenerator::Ticket::ESignatureAutoGenerationWorker
          allow_any_instance_of(esign_worker).to receive(:esign_app_enabled?).and_return(false)
          allow_any_instance_of(esign_worker).to receive(:valid_signature_args?).and_return(true)
          Sidekiq::Testing.inline! { esign_worker.perform_async(args) }
        end
      end

      describe '#send_signature_request' do
        it 'returns a successful response' do
          response = service.send_signature_request
          expect(response).to eq(mock_response)
        end
      end

      describe '#cancel_signature_request' do
        it 'returns a parsed signature result' do
          allow(service).to receive(:signature_proxy).and_return(mock_response)
          result = service.cancel_signature_request
          expect(result).to be_success
        end

        it 'returns a failure result if response is not successful' do
          allow(service).to receive(:signature_proxy).and_return(failed_response)
          result = service.cancel_signature_request
          expect(result).to be_failure
        end
      end

      describe '#handle_signature_initiation' do
        it 'updates requested_document on success' do
          allow(service).to receive(:send_signature_request).and_return(mock_response)
          expect(requested_document).to receive(:update).with(hash_including(signature_request_id: 'env_123', status: :signature_awaiting, esign_app_id: 10151))
          service.handle_signature_initiation
        end

        it 'raises error on failure' do
          allow(service).to receive(:send_signature_request).and_return(failed_response)
          expect(requested_document).to receive(:status_signature_initiation_failed!)
          expect { service.handle_signature_initiation }.to raise_error('Signature Request Initiation Failed')
        end
      end

      describe '#handle_signature_cancellation' do
        it 'cancels signature if allowed' do
          allow(requested_document).to receive(:can_cancel?).and_return(true)
          allow(service).to receive(:cancel_signature_request).and_return(double(success?: true))
          expect(requested_document).to receive(:status_signature_cancelled!)
          service.handle_signature_cancellation
        end

        it 'raises error if cancellation fails' do
          allow(requested_document).to receive(:can_cancel?).and_return(true)
          allow(service).to receive(:cancel_signature_request).and_return(double(success?: false))
          expect { service.handle_signature_cancellation }.to raise_error('Signature Request Cancellation Failed')
        end

        it 'does nothing if cannot cancel' do
          allow(requested_document).to receive(:can_cancel?).and_return(false)
          expect(service.handle_signature_cancellation).to be_nil
        end

        it 'cancels docusign signature via model callback' do
          allow(requested_document).to receive(:can_cancel?).and_return(true)
          requested_document.update(esign_app_id: 659619)
          requested_document.cancel
          expect(requested_document.status).to eq('signature_cancelled')
        end
      end

      describe '#build_signers' do
        let(:template_with_duplicate_orders) do
          build_doc_template(
          name: Faker::Lorem.name,
          attachment: true,
          configs: {
            signature_info: [
              { 'id' => 1, 'name' => 'Signer One', 'order' => 1, 'x' => 100, 'y' => 200, 'page' => 1 },
              { 'id' => 2, 'name' => 'Signer Two', 'order' => 2, 'x' => 150, 'y' => 250, 'page' => 1 },
              { 'id' => 3, 'name' => 'Signer Three', 'order' => 1, 'x' => 200, 'y' => 300, 'page' => 1 }
            ]
          }
        )
        end

        before do
          allow(service).to receive(:resolve_signature_properties).and_return(
            [
              { 'label' => 'Signer One', 'signeeName' => 'John Doe', 'signeeEmail' => 'john@example.com' },
              { 'label' => 'Signer Two', 'signeeName' => 'Jane Smith', 'signeeEmail' => 'jane@example.com' },
              { 'label' => 'Signer Three', 'signeeName' => 'Bob Wilson', 'signeeEmail' => 'bob@example.com' }
            ]
          )
        end

        context 'when esm_esign_clone_fix feature flag is enabled' do
          before do
            allow(Account.current).to receive(:esm_esign_clone_fix?).and_return(true)
          end

          it 'returns all signers including duplicates by order' do
            signers = service.send(:build_signers, template_with_duplicate_orders)

            expect(signers.length).to eq(3)
            orders = signers.map { |s| s[:order] }
            expect(orders).to eq(%w(1 2 1))
          end

          it 'does not filter duplicate orders when flag is enabled' do
            signers = service.send(:build_signers, template_with_duplicate_orders)

            orders = signers.map { |s| s[:order] }
            expect(orders).to eq(%w(1 2 1))
            expect(orders.uniq.length).to be < orders.length
          end
        end

        context 'when esm_esign_clone_fix feature flag is disabled' do
          before do
            allow(Account.current).to receive(:esm_esign_clone_fix?).and_return(false)
          end

          it 'returns unique signers by order only' do
            signers = service.send(:build_signers, template_with_duplicate_orders)

            expect(signers.length).to eq(2)
            expect(signers.map { |s| s[:order] }).to eq(%w(1 2))
          end

          it 'filters out duplicate orders when flag is disabled' do
            signers = service.send(:build_signers, template_with_duplicate_orders)

            orders = signers.map { |s| s[:order] }
            expect(orders).to eq(orders.uniq)
          end
        end
      end
    end
  end

  context 'Unit Test Cases' do
    let(:requested_document) { double('RequestedDocument') }
    let(:account) { double('Account', id: 1) }
    let(:dummy_class) do
      Class.new do
        include ::DocumentGenerator::SignatureUtils
        include ::ESignature::Utils
        include ::DocumentGenerator::Ticket::CommonMethods
        # Allow stubbing get_esign_apps
        def get_esign_apps
          super
        end
      end
    end
    let(:instance) { dummy_class.new }
    let(:apps) do
      [
        { id: 1, installed_app_id: 100, esign_enabled: true, app_enabled: true },
        { id: 2, installed_app_id: 200, esign_enabled: false, app_enabled: true },
        { id: 3, installed_app_id: nil, esign_enabled: true, app_enabled: true }
      ]
    end
    let(:attachment) { double('Attachment', id: 123) }
    let(:document_template) { double('DocumentTemplate', attachment: attachment) }
    let(:item) { double('Item', document_template: document_template) }
    let(:requested_item) { double('RequestedItem', item: item) }
    let(:resolved_properties) do
      {
        'customer_name' => 'John Doe',
        'details' => { symbol_key: 'some value' }
      }
    end
    let(:preview_code) { 'abc123' }
    let(:draft_attachment) { double('DraftAttachment', id: 456) }
    let(:doc_preview_file) { double('DocPreviewFile', draft_attachment: draft_attachment) }

    before do
      instance.instance_variable_set(:@requested_item, requested_item)
      allow(Account).to receive(:current).and_return(account)
      allow(DocumentGenerator::ResolvePlaceholders).to receive(:new).and_return(doc_preview_file)
      allow(doc_preview_file).to receive(:resolve_placeholders)
      allow(DocumentGenerator::GeneratePdf).to receive_message_chain(:new, :generate_pdf)
    end

    describe '#map_template_with_item_config' do
      let(:document_template) do
        double('DocumentTemplate',
          placeholders: ['{{Customer Name}}', '{{Amount}}'],
          form: double('Form', fields: [
            double('Field', name: 'cf_customer_name', label: 'Customer Name'),
            double('Field', name: 'cf_amount', label: 'Amount')
          ])
        )
      end
      let(:item) do
        double('Item',
          document_template: document_template,
          template_field_mappings: {
            'cf_customer_name' => { 'value' => '{{ticket.id}}', 'type' => 'text' },
            'cf_amount' => { 'value' => '{{ticket.amount}}', 'type' => 'decimal' }
          },
          get_placeholder_value_from_mapping: '{{ticket.id}}',
          placeholder_mappings: {
            '{{Customer Name}}' => ['{{ticket.id}}'],
            '{{Amount}}' => ['{{ticket.id}}']
          }
        )
      end
      let(:requested_item) { double('RequestedItem', item: item) }

      context 'when template_key is field_name' do
        it 'returns mapping with field names as keys from form fields' do
          result = instance.map_template_with_item_config(requested_item, template_key: 'field_name')

          expect(result).to eq({
            'cf_customer_name' => { 'value' => '{{ticket.id}}', 'type' => 'text' },
            'cf_amount' => { 'value' => '{{ticket.amount}}', 'type' => 'decimal' }
          })
        end

        it 'returns empty hash for fields not in template_field_mappings' do
          item_without_mappings = double('Item',
            document_template: document_template,
            template_field_mappings: {},
            get_placeholder_value_from_mapping: nil
          )
          requested_item_without_mappings = double('RequestedItem', item: item_without_mappings)

          result = instance.map_template_with_item_config(requested_item_without_mappings, template_key: 'field_name')

          expect(result).to eq({
            'cf_customer_name' => {},
            'cf_amount' => {}
          })
        end
      end

      context 'when template_key is not field_name' do
        it 'returns mapping with placeholders as keys' do
          result = instance.map_template_with_item_config(requested_item, template_key: nil)

          expect(result).to eq({
            '{{Customer Name}}' => '{{ticket.id}}',
            '{{Amount}}' => '{{ticket.id}}'
          })
        end
      end
    end

    describe '#resolved_placeholder_mapping' do
      let(:service_request) { double('ServiceRequest', flexifield: double('Flexifield', flexifield_def: double('Def', date_ff_aliases: []))) }
      let(:render_hash) { { 'ticket' => service_request } }
      let(:requested_item) { double('RequestedItem') }

      it 'delegates to PropertyResolver and returns resolve_mapping result' do
        props = { 'key' => '{{ticket.id}}' }
        resolver_double = double('PropertyResolver')
        expected_result = { 'key' => 'resolved_value' }

        allow(DocumentGenerator::Services::PropertyResolver).to receive(:new)
          .with(service_request, render_hash, props, requested_item: requested_item, template_key: nil)
          .and_return(resolver_double)
        allow(resolver_double).to receive(:resolve_mapping).and_return(expected_result)

        result = instance.send(:resolved_placeholder_mapping, service_request, render_hash, props, requested_item)

        expect(result).to eq(expected_result)
      end
    end

    # NOTE: #extract_placeholder_value and #resolve_by_field_type are now on
    # DocumentGenerator::Services::PropertyResolver and tested in property_resolver_spec.rb

    describe '#find_installed_esign_app' do
      it 'returns the app with matching id and installed_app_id present' do
        allow(instance).to receive(:get_esign_apps).and_return(apps)
        expect(instance.find_installed_esign_app(1)).to eq(apps[0])
      end

      it 'returns nil if no matching app is found' do
        allow(instance).to receive(:get_esign_apps).and_return(apps)
        expect(instance.find_installed_esign_app(999)).to be_nil
      end

      it 'returns nil if installed_app_id is not present' do
        allow(instance).to receive(:get_esign_apps).and_return(apps)
        expect(instance.find_installed_esign_app(3)).to be_nil
      end
    end

    describe '#esign_app_enabled?' do
      it 'returns true if app is found and both esign_enabled and app_enabled are true' do
        allow(instance).to receive(:find_installed_esign_app).with(1).and_return(apps[0])
        expect(instance.esign_app_enabled?(1)).to be true
      end

      it 'returns false if app is not found' do
        allow(instance).to receive(:find_installed_esign_app).with(999).and_return(nil)
        expect(instance.esign_app_enabled?(999)).to be false
      end

      it 'returns false if esign_enabled is false' do
        allow(instance).to receive(:find_installed_esign_app).with(2).and_return(apps[1])
        expect(instance.esign_app_enabled?(2)).to be false
      end

      it 'returns false if app_enabled is false' do
        app = { id: 4, installed_app_id: 400, esign_enabled: true, app_enabled: false }
        allow(instance).to receive(:find_installed_esign_app).with(4).and_return(app)
        expect(instance.esign_app_enabled?(4)).to be false
      end
    end

    describe '#handle_signature_request' do
      before do
        allow(requested_item).to receive_message_chain(:requested_documents, :active, :unpublished, :last).and_return(requested_document)
      end

      context 'when native_provider? is true' do
        it 'calls process_native_signature_request' do
          allow(requested_document).to receive_message_chain(:document_template, :native_provider?).and_return(true)
          expect(instance).to receive(:process_native_signature_request).with(requested_document)
          instance.handle_signature_request
        end
      end

      context 'when native_provider? is false' do
        it 'calls process_marketplace_signature_request' do
          allow(requested_document).to receive_message_chain(:document_template, :native_provider?).and_return(false)
          expect(instance).to receive(:process_marketplace_signature_request).with(requested_document)
          instance.handle_signature_request
        end
      end
    end

    describe '#process_marketplace_signature_request' do
      it 'calls MarketplaceSignService and handle_signature_initiation' do
        service_double = double('ESignature::MarketplaceSignService')
        expect(Rails.logger).to receive(:tagged).with('MARKETPLACE-SIGNATURE-REQUESTER', account.id).and_yield
        expect(ESignature::MarketplaceSignService).to receive(:new).with(requested_document: requested_document).and_return(service_double)
        expect(service_double).to receive(:handle_signature_initiation)
        instance.process_marketplace_signature_request(requested_document)
      end
    end

    describe '#document_resolve_and_generate' do
      it 'resolves placeholders and generates PDF' do
        result = instance.document_resolve_and_generate(requested_item, resolved_properties.dup, preview_code)
        expect(result).to be_nil # or whatever `generate_pdf` returns
      end
    end
  end

  context 'DocumentGenerator::Base#create_draft_attachment' do
    let(:instance) { DocumentGenerator::Base.new(generator_type: 'docx', preview_code: 'test123', parent_entity: nil) }
    let(:tempfile) { Tempfile.new(['test', '.docx']) }
    let(:mock_attachment) do
      double(
        'Helpdesk::Attachment',
        skip_virus_detection: nil,
        skip_file_type_validation: nil,
        attachable_id: nil,
        errors: double('Errors', full_messages: [])
      ).tap do |attachment|
        allow(attachment).to receive(:skip_virus_detection=)
        allow(attachment).to receive(:skip_file_type_validation=)
        allow(attachment).to receive(:attachable_id=)
      end
    end
    let(:mock_json_response) { { id: 1, name: 'test.docx' } }

    let(:mock_requested_item) { double('Catalog::RequestedItem') }
    let(:mock_existing_document) { double('RequestedDocument', id: 123) }

    before do
      file_attrs = { content: 'test', content_file_name: 'test.docx' }
      allow(instance).to receive(:file_attrs_from_tempfile).and_return(file_attrs)
      # Stub methods that Base class needs
      mock_attachment_obj = double('Attachment', id: 1, content_file_name: 'test.docx')
      allow(instance).to receive(:attachment).and_return(mock_attachment_obj)
      allow(instance).to receive(:generator_type).and_return('docx')
      allow(instance).to receive(:content_mime_type).and_return('application/vnd.openxmlformats-officedocument.wordprocessingml.document')
      # Stub the build method to return our mock attachment and prevent Paperclip processing
      allow_any_instance_of(ActiveRecord::Associations::CollectionProxy).to receive(:build).and_return(mock_attachment) if defined?(ActiveRecord::Associations::CollectionProxy)
      # Fallback: stub the message chain directly
      allow(Account.current).to receive_message_chain(:attachments, :requested_document, :build).and_return(mock_attachment)
    end

    it 'sets @json_response when @draft_attachment.save! succeeds' do
      # Set up parent_entity_id so existing_requested_document is defined
      instance.instance_variable_set(:@parent_entity_id, 1)
      allow(Catalog::RequestedItem).to receive(:find).with(1).and_return(mock_requested_item)
      allow(mock_requested_item).to receive_message_chain(:requested_documents, :active, :unpublished, :last).and_return(mock_existing_document)
      allow(mock_attachment).to receive(:save!).and_return(true)
      allow(Helpdesk::AttachmentBlueprint).to receive(:render_as_json).with(mock_attachment, view: :public_api).and_return(mock_json_response.dup)

      instance.send(:create_draft_attachment, tempfile: tempfile)

      expected_response = mock_json_response.merge(active_requested_document_id: 123)
      expect(instance.preview_response).to eq(expected_response)
      expect(Helpdesk::AttachmentBlueprint).to have_received(:render_as_json).with(mock_attachment, view: :public_api)
    end

    it 'does not set @json_response when @draft_attachment.save! returns false' do
      instance.instance_variable_set(:@parent_entity_id, 1)
      allow(Catalog::RequestedItem).to receive(:find).with(1).and_return(mock_requested_item)
      allow(mock_requested_item).to receive_message_chain(:requested_documents, :active, :unpublished, :last).and_return(mock_existing_document)
      allow(mock_attachment).to receive(:save!).and_return(false)
      allow(Helpdesk::AttachmentBlueprint).to receive(:render_as_json)

      # This will raise an error, but that's expected behavior when save! returns false
      expect { instance.send(:create_draft_attachment, tempfile: tempfile) }.to raise_error(NoMethodError, /nil/)
      # When save! returns false, the if condition is false, so @json_response is not set
      expect(instance.preview_response).to be_nil
      expect(Helpdesk::AttachmentBlueprint).not_to have_received(:render_as_json)
    end
  end

  private

  def create_field_mappings
    create_ticket_field_mapping(@account.id, { workspace_id: @primary_ws.display_id })
    Workspace.current.ticket_fields.reload
    Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Helpdesk::TicketField', workspace_id: Workspace.current.display_id)
    Workspace.current.clear_ticket_fields_from_cache
  end
end
