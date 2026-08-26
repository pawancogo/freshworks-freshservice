require 'spec_helper'

describe Itil::ReleaseFieldsController do
  include Itil::AdminHelper
  include WorkspaceHelper

  setup :activate_authlogic

  let(:module_name) {"release"}

  before(:each) do
		login_admin
  end

  it_should_behave_like :CustomFieldActions

  describe 'placeholder' do
    before(:each) do
      field = Account.current.release_fields.find_by(field_type: 'default_subject')
      field_options = {}
      field_options[:meta] = {}
      field_options[:meta][:helptext] = '<' + Faker::Lorem.characters(number: 10)
      field.write_attribute('field_options', field_options.to_json)
      field.save
    end
    it 'should return an error when placeholder with special character is sanitized using RailsSanitizer' do
      get :index
      change_field = RailsSanitizer.full_sanitizer.sanitize(assigns(:form_field_json).to_json)
      # using JSON::Ext::Parser instead of directly calling json.parse
      # because json.parse calls the parse method inside json module which uses yajl
      # yajl returns the valid part of the string instead of throwing ParserError in case of invalid format
      expect { JSON::Ext::Parser.new(change_field).parse }.to raise_error(JSON::ParserError)
    end

    it 'should render the page even if the placeholder or helptext has less than the symbol' do
      get :index
      change_field = assigns(:form_field_json).to_json
      expect { JSON::Ext::Parser.new(change_field).parse }.not_to raise_error(JSON::ParserError)
      expect(response).to be_successful
    end

    it 'should render the page even if the placeholder or helptext has less than the' do
      get :index
      expect(response.body). to include('default_description')
      expect(response).to be_successful
    end
  end

  describe "ESM enabled Account Scenario" do

    before_all do
      @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
      @primary_ws = Workspace.primary_workspace
    end

    it 'custom dropdown field should return enabled value in admin page choices' do
      rel_drop_field = create_custom_field('release', {workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID})
      picklist_array = rel_drop_field.picklist_values.map { |p| p.value }
      @global_ws.make_current
      rel_drop_field.picklist_values.size.should be_eql(picklist_array.size)
      rel_drop_field.ws_picklist_values.size.should be_eql(picklist_array.size)
    end
  end

end
