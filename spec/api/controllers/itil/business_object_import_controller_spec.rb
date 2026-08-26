# frozen_string_literal: true
require 'spec_helper'
Dir.glob("#{Rails.root}/api/app/controllers/itil/api_changes_controller.rb") do |file|
  require file
end
module Itil
  RSpec.describe BusinessObjectImportController, type: :controller, v2_controller: true do
    include ::Itil::BusinessObject::BoConstants
    include ::Itil::BusinessObject::LegoUtil
    @@business_object = nil
    @@business_object_nested = nil

    before do
      setup
      Account.current.features.business_object.create
    end

    before_all do
      create_business_object
      lego_obj = Lego::LegoEntity.new({ name: :test })
      lego_obj.fields = {
          name: 'bo_created_at', label: 'Created At', required: true, type: Itil::BusinessObject::BoConstants::FIELD_TYPES[:date_time],
          filterable: true, visible: false,  editable: false, deleted: false
      }, {
          name: 'bo_updated_at', label: 'Updated At', required: true, type: Itil::BusinessObject::BoConstants::FIELD_TYPES[:date_time],
          filterable: true, visible: true, editable: true, deleted: false
      }, {
          name: 'bo_created_by', label: 'Created By', required: true, type: Itil::BusinessObject::BoConstants::FIELD_TYPES[:auto_complete],
          filterable: true, visible: true, editable: false, deleted: false,
          field_options: { 'field_type' => Itil::BusinessObject::BoConstants::FIELD_OPTIONS_FIELD_TYPE[:auto_complete], 'source_id' => Itil::BusinessObject::BoConstants::LOOKUP_ID_BY_NAME[:requester] }
      }, {
          name: 'test_dropdown', label: 'Dropdown', required: true, type: Itil::BusinessObject::BoConstants::FIELD_TYPES[:auto_complete],
          filterable: true, visible: true, editable: false, deleted: false,
          field_options: { 'field_type' => Itil::BusinessObject::BoConstants::FIELD_OPTIONS_FIELD_TYPE[:drop_down], 'source_id' => Itil::BusinessObject::BoConstants::DD_SOURCE_ID_BY_NAME[:ticket] }
      }, {
          name: 'category', label: 'Category', required: false, type: 'SECTION', filterable: false, visible: true, editable: false,
          deleted: false, field_options: { 'source_id' => 0, 'field_type' => 4, 'field_id' => 299 }, choices: [],
          fields: [
              { name: 'category_dd1', label: 'Category_dd1', required: true, type: 'AUTO_COMPLETE', filterable: true, visible: true, editable: true, deleted: false, position: 1, field_options: {}, choices: [] },
              { name: 'category_dd2', label: 'Category_dd2', required: false, type: 'AUTO_COMPLETE', filterable: true, visible: true, editable: true, deleted: false, position: 2, field_options: {}, choices: [] },
              { name: 'category_dd3', label: 'Category_dd3', required: false, type: 'AUTO_COMPLETE', filterable: true, visible: true, editable: true, deleted: false, position: 3, field_options: {}, choices: [] }
          ]
      }
      @lego_obj = lego_obj
    end

    def create_business_object
      entity_id = 5873
      if @@business_object.nil? then
        business_object = Account.current.business_objects.new
        business_object.title = Faker::Lorem.characters(number: 20)
        business_object.account_id = Account.current.id
        business_object.lego_entity_id = entity_id
        business_object.save
        @@business_object = business_object
      end
    end
    it "business object show import" do
      allow_any_instance_of(Itil::BusinessObjectImportController).to receive(:load_entity).and_return(@lego_obj)
      get(:show_import, controller_params(id: @@business_object.id))
      assert_response(200)
      json_data = JSON.parse(response.body)
      expect(true).to(eq(json_data["success"]))
    end
    it "business object max running import" do
      allow_any_instance_of(Itil::BusinessObjectImportController).to receive(:load_entity).and_return(@lego_obj)
      entity_id = 5873
      import_ids = []
      5.times do
        business_object = Account.current.business_objects.new
        business_object.title = Faker::Lorem.characters(number: 20)
        business_object.account_id = Account.current.id
        business_object.lego_entity_id = entity_id
        business_object.save
        Account.current.business_object_import.new(import_object: business_object.id).save
        (import_ids << business_object.id)
      end
      get(:show_import, controller_params(id: @@business_object.id))
      assert_response(200)
      json_data = JSON.parse(response.body)
      expect(false).to(eq(json_data["success"]))
      import_ids.each do |bo_id|
        Account.current.business_object_import.find_by(import_object: bo_id).destroy
      end
    end
    it "map fields" do
      allow_any_instance_of(Itil::BusinessObjectImportController).to receive(:load_entity).and_return(@lego_obj)
      content = Base64.encode64(File.read('spec/fixtures/files/imports/bo_import.csv'))
      post :match_fields, params: controller_params(id: @@business_object.id, content: content, content_content_type: 'text/csv', content_file_name: 'spec/fixtures/files/imports/bo_import.csv')[:params]
      assert_response(200)
      json_data = JSON.parse(response.body)
      expect(true).to(eq(json_data["success"]))
    end
    it "map fields invalid file" do
      allow_any_instance_of(Itil::BusinessObjectImportController).to receive(:load_entity).and_return(@lego_obj)
      content = Base64.encode64(File.read('spec/fixtures/files/image33kb.jpg'))
      post :match_fields, params: controller_params(id: @@business_object.id, content: content, content_content_type: 'jpg', content_file_name: 'spec/fixtures/files/image33kb.jpg')[:params]
      assert_response(400)
      json_data = JSON.parse(response.body)
      expect(false).to(eq(json_data["success"]))
    end
    it "map fields with no file" do
      allow_any_instance_of(Itil::BusinessObjectImportController).to receive(:load_entity).and_return(@lego_obj)
      post(:match_fields, controller_params(id: @@business_object.id, content: "", content_content_type: "", content_file_name: "", content_file_size: 0, content_updated_at: 1601979916))
      assert_response(400)
      json_data = JSON.parse(response.body)
      expect(false).to(eq(json_data["success"]))
      expect(true).to(eq(json_data["invalid_file"]))
    end
    it "import data with field params" do
      allow_any_instance_of(Itil::BusinessObjectImportController).to receive(:load_entity).and_return(@lego_obj)
      content = Base64.encode64(File.read('spec/fixtures/files/imports/bo_import.csv'))
      post :match_fields, params: controller_params(id: @@business_object.id, content: content, content_content_type: 'text/csv', content_file_name: 'spec/fixtures/files/imports/bo_import.csv')[:params]
      allow_any_instance_of(Itil::BusinessObjectImportController).to receive(:fields_mapped?).and_return(true)
      allow_any_instance_of(Itil::BusinessObjectImportController).to receive(:check_import_status).and_return(true)
      allow_any_instance_of(Itil::BusinessObjectImportController).to receive(:session).and_return(test: ({ file_name: "hello.csv", file_path: "tmp/hello.csv" }))
      post(:enqueue_job, controller_params(id: @@business_object.id, fields: ({})))
      assert_response(200)
      json_data = JSON.parse(response.body)
      expect(false).to(eq(json_data["success"]))
      allow_any_instance_of(Itil::BusinessObjectImportController).to receive(:bo_import_key).and_return(:test)
      post(:enqueue_job, controller_params(id: @@business_object.id, fields: ({ text: 1, number: 2 })))



      assert_response(200)
      json_data = JSON.parse(response.body)
      expect(true).to(eq(json_data["success"]))
      Account.current.business_object_import.find_by(import_object: @@business_object.id)&.destroy
    end
    it "import data with max rows" do
      allow_any_instance_of(Itil::BusinessObjectImportController).to receive(:load_entity).and_return(@lego_obj)
      content = Base64.encode64(File.read('spec/fixtures/files/imports/bo_import.csv'))
      allow_any_instance_of(Itil::BusinessObjectImportController).to receive(:content_of).and_return(("line\n" * 5001))
      post :match_fields, params: controller_params(id: @@business_object.id, content: content, content_content_type: 'text/csv', content_file_name: 'spec/fixtures/files/imports/bo_import.csv')[:params]
      assert_response(200)

      json_data = JSON.parse(response.body)
      expect(false).to(eq(json_data["success"]))
    end
    it "import data with empty file" do
      allow_any_instance_of(Itil::BusinessObjectImportController).to receive(:load_entity).and_return(@lego_obj)
      content = "line_1\\n"
      allow_any_instance_of(Itil::BusinessObjectImportController).to receive(:content_of).and_return(content)
      post :match_fields, params: controller_params(id: @@business_object.id, content: content, content_content_type: 'text/csv', content_file_name: 'spec/fixtures/files/imports/bo_import.csv')[:params]
      assert_response(200)

      json_data = JSON.parse(response.body)
      expect(true).to(eq(json_data["success"]))
    end
    it "import data with empty field params" do
      allow_any_instance_of(Itil::BusinessObjectImportController).to receive(:load_entity).and_return(@lego_obj)
      allow_any_instance_of(Itil::BusinessObjectImportController).to receive(:fields_mapped?).and_return(false)
      allow_any_instance_of(Itil::BusinessObjectImportController).to receive(:load_file_details).and_return(true)
      post(:enqueue_job, controller_params(id: @@business_object.id, fields: ({})))


      assert_response(200)
      json_data = JSON.parse(response.body)
      expect(false).to(eq(json_data["success"]))
    end
    it "import data with import running" do
      allow_any_instance_of(Itil::BusinessObjectImportController).to receive(:load_entity).and_return(@lego_obj)
      allow_any_instance_of(Itil::BusinessObjectImportController).to receive(:fields_mapped?).and_return(false)
      allow_any_instance_of(Itil::BusinessObjectImportController).to receive(:load_file_details).and_return(true)
      allow_any_instance_of(Itil::BusinessObjectImportController).to receive(:import_running?).and_return(true)
      post(:enqueue_job, controller_params(id: @@business_object.id, fields: ({})))
      assert_response(200)
      json_data = JSON.parse(response.body)
      expect(false).to(eq(json_data["success"]))
      expect(true).to(eq(json_data["import_running"]))
      allow_any_instance_of(Itil::BusinessObjectImportController).to receive(:import_running?).and_return(false)
      post(:enqueue_job, controller_params(id: @@business_object.id, fields: ({})))
      assert_response(200)
      json_data = JSON.parse(response.body)
      expect(false).to(eq(json_data["success"]))



    end
    it "import data max running import" do
      allow_any_instance_of(Itil::BusinessObjectImportController).to receive(:load_entity).and_return(@lego_obj)
      entity_id = 5873
      import_ids = []
      5.times do
        business_object = Account.current.business_objects.new
        business_object.title = Faker::Lorem.characters(number: 20)
        business_object.account_id = Account.current.id
        business_object.lego_entity_id = entity_id
        business_object.save
        Account.current.business_object_import.new(import_object: business_object.id).save
        (import_ids << business_object.id)
      end
      allow_any_instance_of(Itil::BusinessObjectImportController).to receive(:load_file_details).and_return(true)
      get(:enqueue_job, controller_params(id: @@business_object.id))
      assert_response(200)
      json_data = JSON.parse(response.body)
      expect(false).to(eq(json_data["success"]))
      expect(true).to(eq(json_data["max_import_reached"]))

      import_ids.each do |bo_id|
        Account.current.business_object_import.find_by(import_object: bo_id).destroy
      end
    end
    it "download sample csv" do
      allow_any_instance_of(Itil::BusinessObjectImportController).to receive(:load_entity).and_return(@lego_obj)
      post(:sample_csv, controller_params(id: @@business_object.id, fields: ({})))
      assert_response(200)
      expect("text/csv").to(eq(response.header["Content-Type"]))
    end

    it 'import data having special character dropdown' do
      lego_obj = LegoEntityFaker.lego_entity_field(:auto_complete, {
        name: 'service_hours',
        label: 'Service Hours',
        source_id: Itil::BusinessObject::BoConstants::DD_SOURCE_ID_BY_NAME[:ticket],
        field_type:  Itil::BusinessObject::BoConstants::FIELD_OPTIONS_FIELD_TYPE[:drop_down]
      })
      allow_any_instance_of(Itil::BusinessObject::DropdownValueResolver).to receive(:requester_dropdown?).and_return(true)
      lego_field_name = lego_obj.field_options[:name].to_sym
      dropdown_hash = {service_hours: [{id: Faker::Number.number(digits: 2), pickable_type: 'Helpdesk::TicketField', value: 'EFG&GH'}]}
      lego_record = Hash.new
      allow_any_instance_of(Import::BusinessObjectImport).to receive(:get_dropdown_key).with(lego_obj).and_return([:value, :display_id])
      importer = Import::BusinessObjectImport.new
      importer.instance_variable_set(:@lego_field_name, lego_field_name)
      importer.instance_variable_set(:@dropdown_hash, dropdown_hash)
      importer.instance_variable_set(:@lego_record, lego_record)
      importer.validate_dropdown_value(lego_obj, 'EFG&GH')
      expect(response.status).to eq(200)
    end
  end
end
