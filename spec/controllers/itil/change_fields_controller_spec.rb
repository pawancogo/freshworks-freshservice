require 'spec_helper'
load 'support/audit_log/json_helper.rb'

describe Itil::ChangeFieldsController do
  include StateFlowHelper
  include Itil::ChangeHelper
  include Itil::AdminHelper
  include WorkspaceHelper
  include Cmdb::CmdbTestHelper
  include ConfigHelper

  setup :activate_authlogic

  let(:module_name) {"change"}

  before_all do
    @account.features.itil_modules.create
    @account.change_fields.where(field_type: "custom_multi_select_dropdown").destroy_all
  end

  before(:each) do
    login_admin
  end

  describe "Change Lifecycle Field Removal Cases" do
    before_all do
      @account.change_fields.custom_fields.destroy_all
      ActsAsTenant.current_tenant = @account
      state_flow = create_state_flow(StateMachine::StateFlow::STATES[:active])
      @state_transition = state_flow.state_transitions.first
    end

    it "Deleting custom field - text" do
      Sidekiq::Testing.inline! do
        custom_field = create_and_add_custom_field_as_mandatory({
                                                                    :field_type => "custom_text".freeze,
                                                                    :state_transition => @state_transition
                                                                })
        form_field = fetch_itil_custom_fields("change")
        form_field.each do |field|
          field[:action] = "delete".freeze if field[:label] == custom_field.label
        end
        put :update, params: { :jsonData => form_field.to_json }
        entry_criteria = @state_transition.reload.entry_criteria
        expect(entry_criteria).to eql([{"fields" => {}}])
      end
    end

    it "Deleting custom field - paragraph" do
      Sidekiq::Testing.inline! do
        custom_field = create_and_add_custom_field_as_mandatory({
                                                                    :field_type => "custom_paragraph".freeze,
                                                                    :state_transition => @state_transition
                                                                })
        form_field = fetch_itil_custom_fields("change")
        form_field.each do |field|
          field[:action] = "delete".freeze if field[:label] == custom_field.label
        end
        put :update, params: { :jsonData => form_field.to_json }
        entry_criteria = @state_transition.reload.entry_criteria
        expect(entry_criteria).to eql([{"fields" => {}}])
      end
    end

    it "Deleting custom field - decimal" do
      Sidekiq::Testing.inline! do
        custom_field = create_and_add_custom_field_as_mandatory({
                                                                    :field_type => "custom_decimal".freeze,
                                                                    :state_transition => @state_transition
                                                                })
        form_field = fetch_itil_custom_fields("change")
        form_field.each do |field|
          field[:action] = "delete".freeze if field[:label] == custom_field.label
        end
        put :update, params: { :jsonData => form_field.to_json }
        entry_criteria = @state_transition.reload.entry_criteria
        expect(entry_criteria).to eql([{"fields" => {}}])
      end
    end

    it "Deleting custom field - number" do
      Sidekiq::Testing.inline! do
        custom_field = create_and_add_custom_field_as_mandatory({
                                                                    :field_type => "custom_number".freeze,
                                                                    :state_transition => @state_transition
                                                                })
        form_field = fetch_itil_custom_fields("change")
        form_field.each do |field|
          field[:action] = "delete".freeze if field[:label] == custom_field.label
        end
        put :update, params: { :jsonData => form_field.to_json }
        entry_criteria = @state_transition.reload.entry_criteria
        expect(entry_criteria).to eql([{"fields" => {}}])
      end
    end

    it "Deleting custom field - date" do
      Sidekiq::Testing.inline! do
        custom_field = create_and_add_custom_field_as_mandatory({
                                                                    :field_type => "custom_date".freeze,
                                                                    :state_transition => @state_transition
                                                                })
        form_field = fetch_itil_custom_fields("change")
        form_field.each do |field|
          field[:action] = "delete".freeze if field[:label] == custom_field.label
        end
        put :update, params: { :jsonData => form_field.to_json }
        entry_criteria = @state_transition.reload.entry_criteria
        expect(entry_criteria).to eql([{"fields" => {}}])
      end
    end

    it "Deleting custom field - checkbox" do
      Sidekiq::Testing.inline! do
        custom_field = create_and_add_custom_field_as_mandatory({
                                                                    :field_type => "custom_checkbox".freeze,
                                                                    :state_transition => @state_transition
                                                                })
        form_field = fetch_itil_custom_fields("change")
        form_field.each do |field|
          field[:action] = "delete".freeze if field[:label] == custom_field.label
        end
        put :update, params: { :jsonData => form_field.to_json }
        entry_criteria = @state_transition.reload.entry_criteria
        expect(entry_criteria).to eql([{"fields" => {}}])
      end
    end

    it "Deleting custom field - nested_field" do
      Sidekiq::Testing.inline! do
        custom_field = create_and_add_custom_field_as_mandatory({
                                                                    :field_type => "nested_field".freeze,
                                                                    :state_transition => @state_transition
                                                                })
        form_field = fetch_itil_custom_fields("change")
        form_field.each do |field|
          field[:action] = "delete".freeze if field[:label] == custom_field.label
        end
        put :update, params: { :jsonData => form_field.to_json }
        entry_criteria = @state_transition.reload.entry_criteria
        expect(entry_criteria).to eql([{"fields" => {}}])
      end
    end
  end
  describe "verification with " do
    it "Create custom field - with placeholder, helptext and field options" do
      form_field = fetch_itil_custom_fields("change")
      label = Faker::Lorem.characters(number: 30)
      field_choices = [
        { 'label' => 'First Choice', 'position' => '0'},
        { 'label' => 'Second Choice', 'position' => '0'}
      ]
      form_field << {"type" => "dropdown", "label" => label, "description" => "", "field_type" => "custom_dropdown", "active" => true, "required" => false, "required_for_closure" => false, "id" => nil, "visible_in_portal" => true, "editable_in_portal" => false, "required_in_portal" => false,
                     "visible_in_approvals_page" => true , "choices" => field_choices, "levels" => [], "action" => "create", "picklist_values_attributes" => [{"value" => "First Choice", "position" => 1}, {"value" => "Second Choice", "position" => 2}],
                     "helptext" => "Helptext for Field #{label}", "placeholder" => "Placeholder for Field #{label}"}
      put :update, params: { jsonData: fix_fields_sequence(form_field).to_json }
      @account.send("change_fields").reload.last.placeholder.should be_eql("Placeholder for Field #{label}")
      form_field = fetch_itil_custom_fields("change")
      field = form_field.detect {|f| f[:label] == label}
      field[:placeholder].should be_eql("Placeholder for Field #{label}")
      field[:helptext].should be_eql("Helptext for Field #{label}")
      field = @account.send("change_fields").last.reload
      field_options = JSON.parse(field[:field_options])
      field_options.dig('meta'.freeze, 'visible_in_portal').should be_eql(true)
      field_options.dig('meta'.freeze, 'editable_in_portal').should be_eql(false)
      field_options.dig('meta'.freeze, 'required_in_portal').should be_eql(false)
      field_options.dig('meta'.freeze, 'visible_in_approvals_page').should be_eql(true)
    end

    it 'should handle xss attack for placeholder, helptext and field_options' do
      form_field = fetch_itil_custom_fields("change")
      label = Faker::Lorem.characters(number: 30)
      field_choices = [
        { 'label' => 'First Choice', 'position' => '0'},
        { 'label' => 'Second Choice', 'position' => '0'}
      ]
      script = "<<c>/<c>sc<c>r<c>ipt/<c>--!<c>><<c>im<c>g+sr<c>c=x+o<c>n<c>e<c>rr<c>or=a<c>l<c>e<c>r<c>t<c>(document.domain)<c>>"
      form_field << {"type" => "dropdown", "label" => label, "description" => "", "field_type" => "custom_dropdown", "active" => true, "required" => false, "required_for_closure" => false, "id" => nil, "visible_in_portal" => true, "editable_in_portal" => false, "required_in_portal" => false,
                     "visible_in_approvals_page" => true , "choices" => field_choices, "levels" => [], "action" => "create", "picklist_values_attributes" => [{"value" => "First Choice", "position" => 1}, {"value" => "Second Choice", "position" => 2}],
                     "helptext" => script, "placeholder" => script}
      put :update, params: { jsonData: fix_fields_sequence(form_field).to_json }
      form_field = fetch_itil_custom_fields("change")
      field = form_field.detect { |f| f[:label] == label }
      field[:placeholder].should be_eql("")
      field[:helptext].should be_eql("")
    end

    it "Create custom text field - with placeholder, helptext and field options" do
      form_field = fetch_itil_custom_fields("change")
      label = Faker::Lorem.characters(number: 30)
      form_field << {"type" => "text", "label" => label, "description" => "", "field_type" => "custom_text", "active" => true, "required" => false, "required_for_closure" => false, "id" => nil,
                     "visible_in_approvals_page" => false, "levels" => [], "action" => "create", "helptext" => "Helptext for Field #{label}", "placeholder" => "Placeholder for Field #{label}", "visible_in_portal" => true, "editable_in_portal" => true, "required_in_portal" => false}
      put :update, params: { jsonData: fix_fields_sequence(form_field).to_json }
      @account.send("change_fields").reload.last.placeholder.should be_eql("Placeholder for Field #{label}")
      form_field = fetch_itil_custom_fields("change")
      field = form_field.detect {|f| f[:label] == label}
      field[:placeholder].should be_eql("Placeholder for Field #{label}")
      field[:helptext].should be_eql("Helptext for Field #{label}")
      field = @account.send("change_fields").last.reload
      field_options = JSON.parse(field[:field_options])
      field_options.dig('meta'.freeze, 'visible_in_portal').should be_eql(true)
      field_options.dig('meta'.freeze, 'editable_in_portal').should be_eql(true)
      field_options.dig('meta'.freeze, 'required_in_portal').should be_eql(false)
      field_options.dig('meta'.freeze, 'visible_in_approvals_page').should be_eql(false)
    end

    it "should create a nested field with placeholder, helptext and field options" do
      form_field = fetch_itil_custom_fields("change")
      label = Faker::Lorem.characters(number: 30)
      field_choices = [
        {
          'label' => 'category 1',
          'position' => '0',
          'nested_options' => [
            {
              'label' => 'subcategory 1',
              'position' => '0',
              'nested_options' => [
                { 'label' => 'item 1', 'position' => '0' },
                { 'label' => 'item 2', 'position' => '0' }
              ]
            },
            {
              'label' => 'subcategory 2',
              'position' => '0',
              'nested_options' => [
                { 'label' => 'item 1', 'position' => '0' },
                { 'label' => 'item 2', 'position' => '0' }
              ]
            },
            {
              'label' => 'subcategory 3',
              'position' => '0'
            }
          ]
        },
        {
          'label' => 'category 2',
          'position' => '0',
          'nested_options' => [
            {
              'label' => 'subcategory 1',
              'position' => '0',
              'nested_options' => [
                { 'label' => 'item 1', 'position' => '0' },
                { 'label' => 'item 2', 'position' => '0' }
              ]
            }
          ]
        }
      ]
      form_field << {"type" => "dropdown", "label" => label, "field_type" => "nested_field", "field_options" => {},
                     "action" => "create", "placeholder" => "Placeholder for Field #{label}", "level2_placeholder" => "Placeholder L2",
                     "level3_placeholder" => "Placeholder L3", "helptext" => "Helptext for Field #{label}", "description" => "", "active" => true,
                     "required" => false, "required_for_closure" => false,
                     "levels" => [{"label" => "Level2", "description" => "", "level" => 2, "id" => nil, "position" => 1, "type" => "dropdown", "action" => "edit"},
                                  {"label" => "Level3", "description" => "", "level" => 3, "id" => nil, "position" => 1, "type" => "dropdown", "action" => "create"}],
                     "position" => 17, "choices" => field_choices,
                      "visible_in_portal" => false, "editable_in_portal" => false, "required_in_portal" => false, "visible_in_approvals_page" => true}
      put :update, params: { jsonData: fix_fields_sequence(form_field).to_json }
      @account.send("change_fields").reload.last.placeholder.should be_eql("Placeholder for Field #{label}")
      form_field = fetch_itil_custom_fields("change")
      field = form_field.detect {|f| f[:label] == label}
      field[:placeholder].should be_eql("Placeholder for Field #{label}")
      field[:helptext].should be_eql("Helptext for Field #{label}")
      field[:level3_placeholder].should be_eql("Placeholder L3")
      field[:level2_placeholder].should be_eql("Placeholder L2")
      field = @account.send("change_fields").last.reload
      field_options = JSON.parse(field[:field_options])
      field_options.dig('meta'.freeze, 'visible_in_portal').should be_eql(false)
      field_options.dig('meta'.freeze, 'editable_in_portal').should be_eql(false)
      field_options.dig('meta'.freeze, 'required_in_portal').should be_eql(false)
      field_options.dig('meta'.freeze, 'visible_in_approvals_page').should be_eql(true)
    end

    it "should enable attachments visible in public change approval page" do
      put :update, params: { public_attachment_json_data: "true", jsonData: "{}" }
      assert_equal(@account.change_approval_attachment?, true)
    end

    it "should disable attachments visible in public change approval page" do
      put :update, params: { public_attachment_json_data: "false", jsonData: "{}" }
      assert_equal(Account.current.change_approval_attachment?, false)
    end
  end

  describe "Create new planning section field" do
    it "should create a planning section field" do
      form_field = fetch_itil_custom_fields("change")
      label = Faker::Lorem.characters(number: 30)
      form_field << {"type" => "text", "label" => label, "description" => "", "field_type" => "planning_field", "active" => true, "required" => false, "required_for_closure" => false, "id" => nil,
                     "levels" => [], "action" => "create", "helptext" => "Helptext for Field #{label}", "placeholder" => "Placeholder for Field #{label}"}
      put :update, params: { :jsonData => form_field.to_json }
      field = @account.change_planning_fields.reload.detect {|f| f.label == label}
      field.should be_truthy
      field.placeholder.should be_eql("Placeholder for Field #{label}")
      field.helptext.should be_eql("Helptext for Field #{label}")
    end
  end

  describe "Create new planning section field with default field_options" do
    it "should create a planning section field with default field_options" do
      form_field = fetch_itil_custom_fields("change")
      label = Faker::Lorem.characters(number: 30)
      form_field << {"type" => "text", "label" => label, "description" => "", "field_type" => "planning_field", "active" => true, "required" => false, "required_for_closure" => false, "id" => nil,
                     "levels" => [], "action" => "create", "helptext" => "Helptext for Field #{label}", "placeholder" => "Placeholder for Field #{label}", "visible_in_portal" => true, "editable_in_portal" => false, "required_in_portal" => false}
      put :update, params: { :jsonData => form_field.to_json }
      field = @account.change_planning_fields.reload.detect {|f| f.label == label}
      field.should be_truthy
      field.placeholder.should be_eql("Placeholder for Field #{label}")
      field.helptext.should be_eql("Helptext for Field #{label}")
      field_options = JSON.parse(field[:field_options])
      field_options.dig('meta'.freeze, 'visible_in_portal').should be_eql(true)
      field_options.dig('meta'.freeze, 'editable_in_portal').should be_eql(true)
      field_options.dig('meta'.freeze, 'required_in_portal').should be_eql(false)
    end
  end

  describe "Change type customization cases" do

    it "should render default fields when no customization done" do
      @account.change_fields.find_by(field_type: "default_change_type").update_column(:field_options, nil)
      expect(Itil::ChangeTypeUtils.enabled_type_ids).to eq([1, 2, 3, 4])
      expect(Itil::ChangeTypeUtils.enabled_change_types.map {|type| type[:value]}).to eq(["Minor", "Standard", "Major", "Emergency"])
    end

    it "should render new map after customized" do
      @account.change_fields.find_by(field_type: "default_change_type").update_column(:field_options, nil)
      field = @account.change_fields.find_by(field_type: "default_change_type")
      options = [{"value" => "Minor", "enabled" => true, "option_id" => 1}, {"value" => "Standard", "enabled" => true, "option_id" => 2},
                 {"value" => "Major", "enabled" => true, "option_id" => 3}, {"value" => "Emergency", "enabled" => true, "option_id" => 4},
                 {"value" => "Retrospective", "enabled" => true, "option_id" => 5}, {"value" => "Significant", "enabled" => true, "option_id" => 6},
                 {"value" => "Pre-approved", "enabled" => true, "option_id" => 7}, {"value" => "Normal", "enabled" => true, "option_id" => 8}]
      field.field_options = {"choices" => options}
      field.save
      new_option = @account.change_fields.reload.detect {|f| f.name == "change_type"}.get_options.select {|m| m[:enabled]}.map {|e| e[:option_id]}
      expect(new_option).to eq([1, 2, 3, 4, 5, 6, 7, 8])
    end

    it "should not show the disabled types" do
      field = @account.change_fields.reload.find_by(field_type: "default_change_type")
      options = [{"value" => "Minor", "enabled" => false, "option_id" => 1}, {"value" => "Standard", "enabled" => false, "option_id" => 2},
                 {"value" => "Major", "enabled" => false, "option_id" => 3}, {"value" => "Emergency", "enabled" => false, "option_id" => 4},
                 {"value" => "Retrospective", "enabled" => true, "option_id" => 5}, {"value" => "Significant", "enabled" => true, "option_id" => 6},
                 {"value" => "Pre-approved", "enabled" => true, "option_id" => 7}, {"value" => "Normal", "enabled" => true, "option_id" => 8}]
      field.field_options = {"choices" => options}
      field.save
      new_option = @account.change_fields.reload.detect {|f| f.name == "change_type"}.get_options.select {|m| m[:enabled]}.map {|e| e[:option_id]}
      expect(new_option).to eq([5, 6, 7, 8])
    end

    it "should show the renamed types" do
      field = @account.change_fields.reload.find_by(field_type: "default_change_type")
      options = [{"value" => "Minor new", "enabled" => false, "option_id" => 1}, {"value" => "Standard", "enabled" => true, "option_id" => 2},
                 {"value" => "Major", "enabled" => false, "option_id" => 3}, {"value" => "Emergency", "enabled" => false, "option_id" => 4},
                 {"value" => "Retrospective new", "enabled" => true, "option_id" => 5}, {"value" => "Significant", "enabled" => true, "option_id" => 6},
                 {"value" => "Pre-approved", "enabled" => true, "option_id" => 7}, {"value" => "Normal", "enabled" => true, "option_id" => 8}]
      field.field_options = {"choices" =>  options}
      field.save
      new_option = @account.change_fields.reload.detect {|f| f.name == "change_type"}.get_options.select {|m| m[:enabled]}.map {|e| e[:value]}
      expect(new_option).to include("Retrospective new")
    end

    it "should list the disabled type ids" do
      field = @account.change_fields.reload.find_by(field_type: 'default_change_type')
      options = [{'value' => 'Minor new', 'enabled' => false, 'option_id' => 1}, {'value' => 'Standard', 'enabled' => true, 'option_id' => 2},
                 {'value' => 'Major', 'enabled' => false, 'option_id' => 3}, {'value' => 'Emergency', 'enabled' => false, 'option_id' => 4},
                 {'value' => 'Retrospective', 'enabled' => true, 'option_id' => 5}, {'value' => 'Significant', 'enabled' => true, 'option_id' => 6},
                 {'value' => 'Pre-approved', 'enabled' => true, 'option_id' => 7}, {'value' => 'Normal', 'enabled' => true, 'option_id' => 8}]
      field.field_options = {'choices' => options}
      field.save
      new_option = @account.change_fields.reload.detect {|f| f.name == "change_type"}.get_options.select {|m| !m[:enabled]}.map {|e| e[:option_id]}
      expect(new_option).to match_array([1, 4, 3])
    end

    it "should list the list name for types" do
      field = @account.change_fields.reload.find_by(field_type: 'default_change_type')
      options = [{'value' => 'Minor new', 'enabled' => false, 'option_id' => 1}, {'value' => 'Standard', 'enabled' => true, 'option_id' => 2},
                 {'value' => 'Major', 'enabled' => false, 'option_id' => 3}, {'value' => 'Emergency', 'enabled' => false, 'option_id' => 4},
                 {'value' => 'Retrospective', 'enabled' => true, 'option_id' => 5}, {'value' => 'Significant', 'enabled' => true, 'option_id' => 6},
                 {'value' => 'Pre-approved', 'enabled' => true, 'option_id' => 7}, {'value' => 'Normal', 'enabled' => true, 'option_id' => 8}]
      field.field_options = {'choices' => options}
      field.save
      new_option = @account.change_fields.reload.detect {|f| f.name == "change_type"}.get_options.select {|m| m[:enabled]}.map {|e| e[:option_id]}
      expect(new_option.length).to eq(5)
      minor_new = @account.change_fields.reload.detect {|f| f.name == "change_type"}.get_options.detect {|type| type[:option_id] == 1}[:value]
      expect(minor_new).to eq("Minor new")
      standard_new = @account.change_fields.reload.detect {|f| f.name == "change_type"}.get_options.detect {|type| type[:option_id] == 2}[:value]
      expect(standard_new).to eq("Standard")
    end

    it "should get the color code for type" do
      new_option = @account.change_fields.reload.detect {|f| f.name == "change_type"}.get_options.detect {|item| item[:value] == "Standard"}[:option_id]
      expect(Itil::ChangeConstants::ALL_TYPES_COLOR_CODE_HASH[new_option]).to eq(Itil::ChangeTypeUtils.type_color_code("Standard"))
    end

    it "should list the disabled types" do
      disabled_ids = Itil::ChangeTypeUtils.disabled_type_ids
      expect(disabled_ids).to eq([5, 6, 7, 8])
    end
  end

  describe "Deleting planning field" do
    let(:label) { Faker::Lorem.characters(number: 30) }
    let(:planning_field_params) do
      {
        type: "text",
        label: label,
        description: "",
        field_type: "planning_field",
        active: true,
        required: false,
        required_for_closure: false,
        id: nil,
        levels: [],
        action: "create",
        helptext: "Helptext for Field #{label}",
        placeholder: "Placeholder for Field #{label}",
        visible_in_portal: true,
        editable_in_portal: false,
        required_in_portal: false
      }
    end

    before do
      form_field = fetch_itil_custom_fields("change")
      form_field << planning_field_params
      put :update, params: {
        jsonData: form_field.to_json,
        cmdbJsonData: {attach_ci_visible: false}.to_json
      }
    end

    it "deletes a planning field successfully" do
      # Arrange - verify field was created
      planning_field = @account.change_planning_fields.reload.find_by(label: label)
      expect(planning_field).to be_present

      # Act - delete the field
      Sidekiq::Testing.inline! do
        form_field = planning_fields
        form_field.each do |field|
          field[:action] = "delete" if field[:label] == label
        end

        put :update, params: {
          jsonData: form_field.to_json,
          cmdbJsonData: {attach_ci_visible: true}.to_json
        }
      end

      # Assert - verify deletion
      expect(@account.change_planning_fields.reload.find_by(label: label)).to be_nil
    end
  end

   it "should create a multiselect dropdown field" do
      form_field = fetch_itil_custom_fields("change")
      label = Faker::Lorem.characters(number: 30)
      field_choices = [
        { 'label' => 'First Choice', 'position' => '0'},
        { 'label' => 'Second Choice', 'position' => '0'}
      ]
      form_field << {"type" => "multi_select_dropdown", "label" => label, "description" => "", "field_type" => "custom_multi_select_dropdown", "active" => true, "required" => false, "required_for_closure" => false, "id" => nil, "visible_in_portal" => true, "editable_in_portal" => false, "required_in_portal" => false,
                     "choices" => field_choices, "levels" => [], "action" => "create", "picklist_values_attributes" => [{"value" => "First Choice", "position" => 1}, {"value" => "Second Choice", "position" => 2}],
                     "helptext" => "Helptext for Field #{label}", "placeholder" => "Placeholder for Field #{label}"}
      put :update, params: { jsonData: form_field.to_json }
      field = @account.change_fields.reload.detect { |f| f.label == label }
      field.field_type.should be_eql("custom_multi_select_dropdown")
      field.placeholder.should be_eql("Placeholder for Field #{label}")
      field.helptext.should be_eql("Helptext for Field #{label}")
   end

  it "should create a multiselect lookup field" do
    form_field = fetch_itil_custom_fields("change")
    label = Faker::Lorem.characters(number: 30)
    field_choices = [
      { 'label' => 'First Choice', 'position' => '0'},
      { 'label' => 'Second Choice', 'position' => '0'}
    ]
    form_field << {"type" => "dropdown", "label" => label, "description" => "", "field_type" => "custom_multi_lookup", "active" => true, "required" => false, "required_for_closure" => false, "id" => nil, "visible_in_portal" => true, "editable_in_portal" => false, "required_in_portal" => false,
                   "levels" => [], "action" => "create", "field_options" => { "data_source" => '1' }, "choices" => field_choices,
                   "helptext" => "Helptext for Field #{label}", "placeholder" => "Placeholder for Field #{label}"
    }
    put :update, params: { jsonData: form_field.to_json }
    field = @account.change_fields.reload.detect { |f| f.label == label }
    field.field_type.should be_eql("custom_multi_lookup")
    field.placeholder.should be_eql("Placeholder for Field #{label}")
    field.helptext.should be_eql("Helptext for Field #{label}")
  end

   it "should create a new custom_content field" do
      label_name = Faker::Lorem.characters(number: 10)
      content = "👍🏻 " + Faker::Lorem.characters(number: 20) + " 😍"
      form_fields = fetch_itil_custom_fields("change")
      form_fields << {type:"content",
                     field_type: "custom_content",
                     label: label_name,
                     description: "",
                     active: true,
                     required: false,
                     required_for_closure: false,
                     visible_in_portal: true,
                     editable_in_portal: true,
                     required_in_portal: false,
                     id: nil,
                     field_options: {content_details: content},
                     choices: [],
                     levels: [],
                     action: "create"}
      put :update, params: { jsonData: form_fields.to_json }
      field = @account.change_fields.reload.detect { |f| f.label == label_name }
      field.field_options[:content_details].should be_eql(content)
      field.field_type.should be_eql("custom_content")
   end

  it "should create a non English change field" do
    form_field = fetch_itil_custom_fields("change")
    label = "మార్పు"
    form_field << {"type" => "text", "label" => label, "description" => "", "field_type" => "custom_text", "active" => true, "id" => nil,
                   "action" => "create", "helptext" => "Helptext for Field #{label}", "placeholder" => "Placeholder for Field #{label}"}
    put :update, params: { :jsonData => form_field.to_json }
    field = @account.change_fields.reload.detect {|f| f.label == label}
    field.should be_truthy
    field.placeholder.should be_eql("Placeholder for Field #{label}")
    field.helptext.should be_eql("Helptext for Field #{label}")
  end

  describe "field label customization case" do
    labels = ["Change Type", "Status", "Priority", "Impact", "Risk", "Planned Start Date", "Planned End Date", "Maintenance Window"]

    %w[change_type status priority impact risk planned_start_date planned_end_date change_window].each do |field_name|
      it "renaming #{field_name} label" do
        allow_any_instance_of(Account).to receive(:change_fields_rename?).and_return(true)
        custom_label = "update_#{field_name}_label"
        form_field = fetch_itil_custom_fields('change')
        form_field.detect { |field| field[:field_type] == "default_#{field_name}" }.merge!({ action: 'edit', label: custom_label })
        put :update, params: { jsonData: form_field.to_json }
        field = @account.change_fields.find_by(field_type: "default_#{field_name}")
        expect(field[:label]).to eql(custom_label)
      end
    end
  end

  it 'should edit and update status choice' do
    allow_any_instance_of(Account).to receive(:change_fields_rename?).and_return(true)
    custom_label = 'updated_status_choice'
    form_field = fetch_itil_custom_fields('change')
    form_field.detect { |field| field[:field_type] == 'default_status' }.merge!({ action: 'edit', type: 'dropdown' })
    form_field.detect { |field| field[:field_type] == 'default_status' }[:choices].first[:name] = custom_label
    put :update, params: { jsonData: form_field.to_json }
    field_choice = @account.itil_statuses.detect { |choice| choice[:custom_field_type] == 'Itil::ChangeField' && choice[:name] == custom_label }
    expect(field_choice.name).to eql(custom_label)
    field_choice.name = "Open"
    @account.clear_change_fields_from_cache
  end

  it 'should update sla timer of a status' do
    form_field = fetch_itil_custom_fields('change')
    form_field.detect { |field| field[:field_type] == 'default_status' }.merge!({ action: 'edit', type: 'dropdown' })
    choice = form_field.detect { |field| field[:field_type] == 'default_status' }[:choices].detect { |c| c[:name] == 'Awaiting Approval' }
    choice[:sla_timer] = 'on'
    put :update, params: { jsonData: form_field.to_json }
    field_choice = @account.itil_statuses.detect { |choice| choice[:custom_field_type] == 'Itil::ChangeField' && choice[:name] == 'Awaiting Approval' }
    expect(field_choice.sla_timer).to eq('on')
    @account.clear_change_fields_from_cache
  end

  describe "Priority choice rename cases" do

    it 'should edit and update priority choice' do
      allow_any_instance_of(Account).to receive(:change_fields_rename?).and_return(true)
      @account.change_fields.find_by(field_type: 'default_priority').update_column(:field_options, nil)
      field = @account.change_fields.reload.find_by(field_type: 'default_priority')
      options = [{"value" => "LOW", "enabled" => true, "option_id" => 1},
                 {"value" => "Medium", "enabled" => true, "option_id" => 2},
                 {"value" => "High", "enabled" => true, "option_id" => 3},
                 {"value" => "Urgent", "enabled" => true, "option_id" => 4}]
      field.field_options = {"choices" => options}
      field.save
      new_option = @account.change_fields.reload.detect { |f| f.name == 'priority' }.get_options
      expect(new_option.first[:value]).to eql('LOW')
    end

    it 'should display renamed priority choice' do
      allow_any_instance_of(Account).to receive(:change_fields_rename?).and_return(true)
      field_options = fetch_itil_custom_fields('change').detect { |field| field[:field_type] == 'default_priority' }[:choices]
      renamed_choices = Itil::ChangeConstants.priorities_list_name
      first_choice = renamed_choices.first
      expect(field_options.detect { |i| i[:option_id] == 1 }[:value]).to eql(first_choice[1])
    end

    it 'should display renamed api priority choices' do
      allow_any_instance_of(Account).to receive(:change_fields_rename?).and_return(true)
      field_options = fetch_itil_custom_fields('change').detect { |field| field[:field_type] == 'default_priority' }[:choices]
      renamed_choices = Itil::ChangeConstants.api_priorities_list
      first_choice = renamed_choices.first
      expect(field_options.detect { |i| i[:option_id] == 1 }[:value]).to eql(first_choice[:value])
    end

    it "should get customised priority choices" do
      allow_any_instance_of(Account).to receive(:change_fields_rename?).and_return(true)
      field_options = fetch_itil_custom_fields('change').detect { |field| field[:field_type] == 'default_priority' }[:choices]
      renamed_choices = Itil::ChangeConstants.priorities_list
      expect(field_options.detect { |i| i[:option_id] == 1 }[:value]).to eql(renamed_choices.first[0])
    end
  end

  describe "Impact choice rename cases" do

    it 'should edit and update impact choice' do
      allow_any_instance_of(Account).to receive(:change_fields_rename?).and_return(true)
      @account.change_fields.find_by(field_type: 'default_impact').update_column(:field_options, nil)
      field = @account.change_fields.reload.find_by(field_type: 'default_impact')
      options = [{"value" => "LOW", "enabled" => true, "option_id" => 1},
                 {"value" => "Medium", "enabled" => true, "option_id" => 2},
                 {"value" => "High", "enabled" => true, "option_id" => 3}]
      field.field_options = {"choices" => options}
      field.save
      new_option = @account.change_fields.reload.detect { |f| f.name == 'impact' }.get_options
      expect(new_option.first[:value]).to eql('LOW')
    end

    it 'should display renamed impact choice' do
      allow_any_instance_of(Account).to receive(:change_fields_rename?).and_return(true)
      field_options = fetch_itil_custom_fields('change').detect { |field| field[:field_type] == 'default_impact' }[:choices]
      renamed_choices = Itil::ChangeConstants.impact_list_name
      first_choice = renamed_choices.first
      expect(field_options.detect { |i| i[:option_id] == 1 }[:value]).to eql(first_choice[1])
    end

    it 'should display renamed api impact choices' do
      allow_any_instance_of(Account).to receive(:change_fields_rename?).and_return(true)
      field_options = fetch_itil_custom_fields('change').detect { |field| field[:field_type] == 'default_impact' }[:choices]
      renamed_choices = Itil::ChangeConstants.api_impact_list
      first_choice = renamed_choices.first
      expect(field_options.detect { |i| i[:option_id] == 1 }[:value]).to eql(first_choice[:value])
    end

    it "should get customised impact choices" do
      allow_any_instance_of(Account).to receive(:change_fields_rename?).and_return(true)
      field_options = fetch_itil_custom_fields('change').detect { |field| field[:field_type] == 'default_impact' }[:choices]
      renamed_choices = Itil::ChangeConstants.impact_list
      expect(field_options.detect { |i| i[:option_id] == 1 }[:value]).to eql(renamed_choices.first[0])
    end

  end

  describe 'Asset association fields' do
    let(:fields) { ['name', 'department_name', @account.ci_types.hardware.ci_type_fields.first.id, create_ci_type_field.id] }

    it 'should display asset fields from constants' do
      asset_field_labels = get_asset_association_field_headers

      get :index

      assigns[:ci_fields_json].each_with_index do |field, i|
        expect(field).to be_eql(asset_field_labels[i])
      end
    end

    it 'should return asset association fields from db configs' do
      config = create_asset_association_config('change', fields).config
      asset_field_labels = get_asset_association_field_headers(config[:asset_association_fields])

      get :index

      assigns[:ci_fields_json].each_with_index do |field, i|
        expect(field).to be_eql(asset_field_labels[i])
      end
    end

    it 'should not return workspace field from config when account is single workspace' do
      config_fields_with_workspace = fields + [Cmdb::AssetAssociationConstants::WORKSPACE_FIELD_NAME]
      create_asset_association_config('change', config_fields_with_workspace)
      allow(Workspace).to receive(:multi_workspace_mode?).and_return(false)
      get :index
      actual_fields = assigns[:ci_fields_json].map { |field| field[:name] }.compact
      expect(actual_fields).not_to include(Cmdb::AssetAssociationConstants::WORKSPACE_FIELD_NAME)
    end

    it 'should return asset association fields from db with msp mode for department' do
      allow_any_instance_of(Account).to receive(:msp_enabled?).and_return(true)
      config = create_asset_association_config('change', fields).config
      asset_field_labels = get_asset_association_field_headers(config[:asset_association_fields])

      get :index

      assigns[:ci_fields_json].each_with_index do |field, i|
        expect(field).to be_eql(asset_field_labels[i])
      end
    end

    it 'should translate asset field\'s label for other language' do
      I18n.locale = :fr
      current_user.update(language: "fr")

      config = create_asset_association_config('change', fields).config
      asset_field_labels = get_asset_association_field_headers(config[:asset_association_fields])

      get :index

      assigns[:ci_fields_json].each_with_index do |field, i|
        expect(field).to be_eql(asset_field_labels[i])
      end
    ensure
      I18n.locale = I18n.default_locale
      current_user.update(language: I18n.default_locale.to_s)
    end
  end

  describe "Risk choices customization case" do

    it 'should edit and update risk choice' do
      allow_any_instance_of(Account).to receive(:change_fields_rename?).and_return(true)
      @account.change_fields.find_by(field_type: 'default_risk').update_column(:field_options, nil)
      field = @account.change_fields.reload.find_by(field_type: 'default_risk')
      options = [{"value" => "LOW", "enabled" => true, "option_id" => 1},
                 {"value" => "Medium", "enabled" => true, "option_id" => 2},
                 {"value" => "High", "enabled" => true, "option_id" => 3},
                 {"value" => "Very High", "enabled" => true, "option_id" => 4}]
      field.field_options = {"choices" => options}
      field.save
      new_option = @account.change_fields.reload.detect { |f| f.name == 'risk' }.get_options
      expect(new_option.first[:value]).to eql('LOW')
    end

    it 'should display renamed risk choice' do
      allow_any_instance_of(Account).to receive(:change_fields_rename?).and_return(true)
      field_options = fetch_itil_custom_fields('change').detect { |field| field[:field_type] == 'default_risk' }[:choices]
      renamed_choices = Itil::ChangeConstants.risk_list_name
      first_choice = renamed_choices.first
      expect(field_options.detect { |i| i[:option_id] == 1 }[:value]).to eql(first_choice[1])
    end

    it 'should display renamed api risk choices' do
      allow_any_instance_of(Account).to receive(:change_fields_rename?).and_return(true)
      field_options = fetch_itil_custom_fields('change').detect { |field| field[:field_type] == 'default_risk' }[:choices]
      renamed_choices = Itil::ChangeConstants.api_risk_list
      first_choice = renamed_choices.first
      expect(field_options.detect { |i| i[:option_id] == 1 }[:value]).to eql(first_choice[:value])
    end

    it "should get customised risk choices" do
      allow_any_instance_of(Account).to receive(:change_fields_rename?).and_return(true)
      field_options = fetch_itil_custom_fields('change').detect { |field| field[:field_type] == 'default_risk' }[:choices]
      renamed_choices = Itil::ChangeConstants.risk_list
      expect(field_options.detect { |i| i[:option_id] == 1 }[:value]).to eql(renamed_choices.first[0])
    end
  end

  describe "Verification of fields with duplicate names" do
      default_field_names = %w[change_type status priority impact risk planned_start_date planned_end_date change_window]
      it "should not create custom field with same name as default field" do
        form_field = fetch_itil_custom_fields("change")
        default_field_names.each do |label|
          form_field << {"type" => "text", "label" => label, "description" => "", "field_type" => "custom_text", "active" => true, "required" => false, "required_for_closure" => false, "id" => nil,
                         "levels" => [], "action" => "create", "helptext" => "Helptext for Field #{label}", "placeholder" => "Placeholder for Field #{label}"}
        end
        put :update, params: { jsonData: form_field.to_json }
        default_field_names.each do |label|
          field = @account.change_fields.reload.detect { |f| f.label == label }
          field.should be_nil
        end
      end

      it "should not create nested custom field with same name as default field" do
        form_field = fetch_itil_custom_fields("change")
        level1_label = Faker::Lorem.characters(number: 30)
        default_field_names.each do |label|
          form_field << {"type" => "dropdown", "label" => level1_label, "field_type" => "nested_field", "field_options" => {},
                         "action" => "create", "placeholder" => "Placeholder for Field #{level1_label}", "level2_placeholder" => "Placeholder L2",
                         "level3_placeholder" => "Placeholder L3", "helptext" => "Helptext for Field #{level1_label}", "description" => "", "active" => true,
                         "required" => false, "required_for_closure" => false,
                         "levels" => [{"label" => label, "description" => "", "level" => 2, "id" => nil, "position" => 1, "type" => "dropdown", "action" => "edit"},
                                      {"label" => label, "description" => "", "level" => 3, "id" => nil, "position" => 1, "type" => "dropdown", "action" => "create"}],
                         "position" => 17, "choices" => [
                          {
                            'label' => 'category 1',
                            'position' => '0',
                            'nested_options' => [
                              {
                                'label' => 'subcategory 1',
                                'position' => '0',
                                'nested_options' => [
                                  { 'label' => 'item 1', 'position' => '0' },
                                  { 'label' => 'item 2', 'position' => '0' }
                                ]
                              },
                              {
                                'label' => 'subcategory 2',
                                'position' => '0',
                                'nested_options' => [
                                  { 'label' => 'item 1', 'position' => '0' },
                                  { 'label' => 'item 2', 'position' => '0' }
                                ]
                              },
                              {
                                'label' => 'subcategory 3',
                                'position' => '0'
                              }
                            ]
                          },
                          {
                            'label' => 'category 2',
                            'position' => '0',
                            'nested_options' => [
                              {
                                'label' => 'subcategory 1',
                                'position' => '0',
                                'nested_options' => [
                                  { 'label' => 'item 1', 'position' => '0' },
                                  { 'label' => 'item 2', 'position' => '0' }
                                ]
                              }
                            ]
                          }
                        ],
                         "visible_in_portal" => false, "editable_in_portal" => false, "required_in_portal" => false, "visible_in_approvals_page" => true}
        end
        put :update, params: { jsonData: form_field.to_json }
        field = @account.change_fields.reload.detect { |f| f.label == level1_label }
        field.should be_nil
      end

      it "should not create custom planning field with same name as default field" do
        form_field = fetch_itil_custom_fields("change")
        default_field_names.each do |label|
          form_field << {"type" => "text", "label" => label, "description" => "", "field_type" => "planning_field", "active" => true, "required" => false, "required_for_closure" => false, "id" => nil,
                         "levels" => [], "action" => "create", "helptext" => "Helptext for Field #{label}", "placeholder" => "Placeholder for Field #{label}", "visible_in_portal" => true, "editable_in_portal" => false, "required_in_portal" => false}
        end
        put :update, params: { jsonData: form_field.to_json }
        default_field_names.each do |label|
          field = @account.change_planning_fields.reload.detect { |f| f.label == label }
          field.should be_nil
        end
      end
  end

  it_should_behave_like :CustomFieldActions

  describe 'placeholder' do
    before(:each) do
      field = Account.current.change_fields.find_by(field_type: 'default_subject')
      field_options = field.field_options
      field_options[:meta][:helptext] = '<' + Faker::Lorem.characters(number: 10)
      field.write_attribute('field_options', field_options.to_json)
      field.save
    end
    it 'should return an error when placeholder with special character is sanitized using RailsSanitizer' do
      get :index
      change_field = RailsSanitizer.full_sanitizer.sanitize(assigns(:form_field_json).to_json)
      # using JSON::Ext::Parser to validate instead of directly calling json.parse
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
      @other_ws = create_workspaces
    end

    it 'status field should return enabled value in admin page choices' do
      status_field = Account.current.change_fields.where(field_type: 'default_status').first
      status_field.added_choices = []
      status_field.enabled_choices = []
      @primary_ws.make_current
      allow(status_field).to receive(:global_field?).and_return(true)
      status_field.itil_statuses.first.safe_send(:choice_ws_enabled)
      status_field.safe_send(:collect_enabled_choices)
      status_field.safe_send(:create_mapping_data, status_field.itil_statuses.pluck(:status_id), @primary_ws)
      @primary_ws.change_status_values_from_cache
      @global_ws.change_status_values_from_cache
      @primary_ws.clear_change_status_values_from_cache
      status_field.itil_statuses.first.safe_send(:choice_ws_enabled)
      Itil::Status.itil_status_names_from_cache(Account.current, 'change', @global_ws)
      Itil::Status.clear_status_cache('change', Account.current.id)
    end
    it 'custom dropdown field should return enabled value in admin page choices' do
      @global_ws.make_current
      change_drop_field = create_change_multiselect_dropdown_field(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
      change_drop_field.picklist_values.size.should be_eql(4)
      change_drop_field.ws_picklist_values.size.should be_eql(4)
      expect(change_drop_field.choices(nil, true)[0][3]).to eq(true)
      change_drop_field.added_choices = ['First Choice']
      change_drop_field.enabled_choices = ['First Choice', 'Second Choice', 'Third Choice']
      change_drop_field.safe_send(:collect_enabled_choices)
      @primary_ws.make_current
      change_drop_field.ws_picklist_values.size.should be_eql(4)
      change_drop_field.enabled_choices = ['First Choice', 'Second Choice']
      change_drop_field.safe_send(:collect_enabled_choices)
      expect(change_drop_field.choices(nil, true)[2][3]).to eq(false)
      change_drop_field.ws_picklist_values.size.should be_eql(4)
      change_drop_field.added_choices = ['Third Choice']
      change_drop_field.enabled_choices = ['First Choice', 'Second Choice', 'Third Choice']
      change_drop_field.safe_send(:collect_enabled_choices)
      expect(change_drop_field.choices(nil, true)[2][3]).to eq(true)
    end

    it 'should return change cache fields' do
      @account.change_fields.custom_fields.destroy_all
      # global workspace cache
      @global_ws.make_current
      create_change_multiselect_dropdown_field(@global_ws.display_id)
      Account.current.clear_change_multi_select_fields_from_cache
      create_pcr_field_mapping(@account.id, {workspace_id: @global_ws.display_id, type: Itil::ChangeField})
      Workspace.current.change_fields.reload
      Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Itil::ChangeField', workspace_id: @global_ws.display_id)
      Workspace.current.clear_change_cache_variables
      Workspace.current.clear_change_fields_from_cache
      change_fields = Workspace.current.change_fields_from_cache
      expect(change_fields.length).to eq(Workspace.current.change_fields.length)

      # primary workspace cache
      @primary_ws.make_current
      create_pcr_field_mapping(@account.id, {workspace_id: @primary_ws.display_id, type: Itil::ChangeField})
      create_change_multiselect_dropdown_field(@primary_ws.display_id)
      create_custom_field('change', {workspace_id: @primary_ws.display_id, field_type: 'custom_date'})
      Account.current.clear_change_multi_select_fields_from_cache
      create_pcr_field_mapping(@account.id, {workspace_id: @primary_ws.display_id, type: Itil::ChangeField})
      Workspace.current.change_fields.reload
      Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Itil::ChangeField', workspace_id: @primary_ws.display_id)
      Workspace.current.change_fields.reload
      Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: "Itil::ChangeField", workspace_id: Workspace.current.display_id)
      Workspace.current.clear_change_cache_variables
      Workspace.current.clear_change_fields_from_cache
      Workspace.current.all_change_fields_from_cache
      Workspace.current.custom_change_dropdown_fields_from_cache
      Workspace.current.change_planning_fields_from_cache
      Workspace.current.change_fields_from_cache
      Workspace.current.change_multi_select_fields_from_cache
      Workspace.current.change_nested_fields_from_cache
      Workspace.current.custom_change_date_fields_from_cache
      change_fields = Workspace.current.change_fields_from_cache
      expect(change_fields.length).to eq(Workspace.current.change_fields.length)

      @other_ws.make_current
      create_pcr_field_mapping(@account.id, {workspace_id: @other_ws.display_id, type: Itil::ChangeField})
      Workspace.current.change_fields.reload
      Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: "Itil::ChangeField", workspace_id: Workspace.current.display_id)
      Workspace.current.clear_change_cache_variables
      Workspace.current.clear_change_fields_from_cache
      Workspace.current.change_fields_from_cache
      Workspace.current.clear_change_cache_variables
    end

    it 'should clear form fields cache on update' do
      @primary_ws.make_current
      create_pcr_field_mapping(@account.id, {workspace_id: @primary_ws.display_id, type: Itil::ChangeField}) if @primary_ws.change_fields.blank?
      allow_any_instance_of(Itil::ChangeFieldsController).to receive(:esm_allowed?).and_return(true)
      form_field = fetch_itil_custom_fields("change")
      put :update, params: { jsonData: form_field.to_json , workspace_id: @primary_ws.display_id}
      expect(response.status).to eq(302)
    end

    it 'should create global custom_text field with correct position in local workspaces' do
      allow_any_instance_of(Itil::ChangeFieldsController).to receive(:esm_allowed?).and_return(true)
      @global_ws.make_current
      create_pcr_field_mapping(@account.id, {workspace_id: @global_ws.display_id, type: Itil::ChangeField}) if @global_ws.change_fields.blank?
      create_pcr_field_mapping(@account.id, {workspace_id: @primary_ws.display_id, type: Itil::ChangeField}) if @primary_ws.change_fields.blank?
      expected_position = Itil::CustomFormFieldWsMapping.where(account_id: @account.id, workspace_id: @primary_ws.display_id).maximum(:position).to_i + 1
      form_field = fetch_itil_custom_fields('change')
      label = Faker::Lorem.characters(number: 30)
      form_field << { type: :text, label: label, description: '', field_type: :custom_text, active: true, required: false, required_for_closure: false,
                     visible_in_approvals_page: false, action: :create, visible_in_portal: true, editable_in_portal: true, required_in_portal: false }
      put :update, params: { jsonData: form_field.to_json , workspace_id: @global_ws.display_id}
      expect(response.status).to eq(302)
      @primary_ws.make_current
      created_field = @primary_ws.change_fields.detect { |field| field.label == label }
      expect(created_field.position).to be_eql(expected_position)
    end

    it 'should allow to edit global field only with position value in local workspaces' do
      allow_any_instance_of(Itil::ChangeFieldsController).to receive(:esm_allowed?).and_return(true)
      @primary_ws.make_current
      create_pcr_field_mapping(@account.id, {workspace_id: @global_ws.display_id, type: Itil::ChangeField}) if @global_ws.change_fields.blank?
      create_pcr_field_mapping(@account.id, {workspace_id: @primary_ws.display_id, type: Itil::ChangeField}) if @primary_ws.change_fields.blank?
      form_field = fetch_itil_custom_fields('change')
      max_position = Itil::CustomFormFieldWsMapping.where(account_id: @account.id, workspace_id: @primary_ws.display_id).maximum(:position).to_i + 1
      field_type = 'default_status'
      form_field.detect { |field| field[:field_type] == field_type }.merge!({ action: 'edit', label:  'Testing', position: max_position})
      put :update, params: { jsonData: form_field.to_json , workspace_id: @primary_ws.display_id}
      expect(response.status).to eq(302)
      @primary_ws.make_current
      updated_field = @primary_ws.change_fields.detect { |field| field.field_type == field_type }
      expect(updated_field.label).should_not be_eql('Testing')
    end

    it 'should allow to edit global custom field only with position value in local workspaces without resetting field options' do
      allow_any_instance_of(Itil::ChangeFieldsController).to receive(:esm_allowed?).and_return(true)
      @primary_ws.make_current
      create_pcr_field_mapping(@account.id, {workspace_id: @global_ws.display_id, type: Itil::ChangeField}) if @global_ws.change_fields.blank?
      create_pcr_field_mapping(@account.id, {workspace_id: @primary_ws.display_id, type: Itil::ChangeField}) if @primary_ws.change_fields.blank?
      global_custom_field = create_custom_field('change', field_type: 'custom_text',  workspace_id: @global_ws.display_id )
      option_values = { visible_in_portal: true, editable_in_portal: true, required_in_portal: true, visible_in_approvals_page: true }
      global_custom_field.update(field_options: { 'meta' => option_values })
      form_field = fetch_itil_custom_fields('change')
      max_position = Itil::CustomFormFieldWsMapping.where(account_id: @account.id, workspace_id: @primary_ws.display_id).maximum(:position).to_i + 1
      form_field.detect { |field| field[:name] == global_custom_field.name }.merge!({ action: 'edit', position: max_position, field_options: {'meta' => {'visible_in_portal' => true, 'editable_in_portal' => true, 'required_in_portal' => true, 'visible_in_approvals_page' => true}}
})
      put :update, params: { jsonData: form_field.to_json , workspace_id: @primary_ws.display_id}
      expect(response.status).to eq(302)
      @primary_ws.make_current
      expect(global_custom_field.reload.field_options[:meta].with_indifferent_access).to eq(option_values.with_indifferent_access)
    end

    it 'should not allow to edit other_ws in primary_ws' do
      allow_any_instance_of(Itil::ChangeFieldsController).to receive(:esm_allowed?).and_return(true)
      @primary_ws.make_current
      create_pcr_field_mapping(@account.id, {workspace_id: @global_ws.display_id, type: Itil::ChangeField}) if @global_ws.change_fields.blank?
      create_pcr_field_mapping(@account.id, {workspace_id: @primary_ws.display_id, type: Itil::ChangeField}) if @primary_ws.change_fields.blank?
      form_field = fetch_itil_custom_fields('change')
      allow_any_instance_of(Itil::ChangeField).to receive(:global_field?).and_return(false)
      form_field.detect { |field| field[:field_type] == 'default_status' }.merge!({ action: 'edit', label:  'Testing'})
      put :update, params: { jsonData: form_field.to_json , workspace_id: @primary_ws.display_id}
      expect(response.status).to eq(302)
      updated_field = @primary_ws.change_fields.detect { |field| field.field_type == 'default_status' }
      expect(updated_field.label).should_not be_eql('Testing')
    end

    it 'should get the change fields' do
      @primary_ws.make_current
      create_pcr_field_mapping(@account.id, {workspace_id: @primary_ws.display_id, type: Itil::ChangeField}) if @primary_ws.change_fields.blank?
      allow_any_instance_of(Itil::ChangeFieldsController).to receive(:esm_allowed?).and_return(true)
      get :index, params: { workspace_id: @primary_ws.display_id }
      expect(response.status).to eq(200)
    end

    it 'should create field mapping for change analysis field' do
      Account.current.change_planning_fields.where(field_type: 'planning_fields').destroy_all
      allow(Workspace).to receive(:current).and_return(@global_ws)
      pl_field = create_change_planning_field(workspace_id: @global_ws.display_id)
      pl_field.parsed_field_options
      expect(pl_field&.ws_field_mappings&.count).to eq(Account.current.workspaces.count)
    ensure
      Account.current.change_planning_fields.where(field_type: 'planning_fields').destroy_all
    end
  end

  it "should update asset association config to change fields config" do
    ::Config.destroy_change_asset_fields!
    type_field = @account.ci_type_fields.first
    payload =  [
      {
        name: "name",
        position: 1
      },
      {
        name: "group_name",
        position: 2
      },
      {
        type_field_id: type_field.id,
        position: 3
      }
    ]
    put :update, params: { jsonData: "{}", assetAssociationConfig: payload.to_json }
    change_config = Config.change_asset_fields
    assert_equal({ name: payload[0][:name], position: payload[0][:position] } , change_config.config[:asset_association_fields][0])
    assert_equal({ name: payload[1][:name], position: payload[1][:position] }, change_config.config[:asset_association_fields][1])
    assert_equal({ type_field_id: type_field.id, position: payload[2][:position] }, change_config.config[:asset_association_fields][2])
  end

  it "should restrict updating without name for asset association config" do
    ::Config.destroy_change_asset_fields!
    Config.change_asset_fields = { asset_association_fields: [ {name: "Name", position: 1}]}
    put :update, params: { jsonData: "{}",
        assetAssociationConfig: [
          {
            name: "group_name",
            position: 1
          },
        ].to_json }
    change_config = Config.change_asset_fields
    assert_equal({ name: "Name", position: 1 } , change_config.config[:asset_association_fields][0])
  end

  it "Deleting custom form field - drop_down_lookup" do
    lookup_field = create_change_lookup_field
    ws = lookup_field.workspace.make_current
    create_pcr_field_mapping(@account.id, {workspace_id: ws.display_id, type: Itil::ChangeField})
    Workspace.current.change_fields.reload
    Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Itil::ChangeField', workspace_id: ws.display_id)
    Sidekiq::Testing.inline! do
      @default_fields = []
      put :update, params: { jsonData: @default_fields.push({type:"lookup",
                                               field_type: "custom_lookup",
                                               name: lookup_field.name,
                                               label: lookup_field.label,
                                               label_in_portal: lookup_field.label,
                                               description: "",
                                               active: true,
                                               required: false,
                                               required_for_closure: false,
                                               visible_in_portal: true,
                                               editable_in_portal: true,
                                               required_in_portal: false,
                                               id: lookup_field.id,
                                               field_options: {data_source: "#{Faker::Number.digit}", conditions: []},
                                               choices: [],
                                               levels: [],
                                               action: "delete"}).to_json }
   end
  expect(Itil::CustomFormField.find_by(id: lookup_field.id)).to eq(nil)
  end

  describe '#serialize_fields' do
    let(:controller) { described_class.new }
    let(:field_details) do
        {
          field_type: "default_status",
          description: "Change status",
          position: 4,
          active: true,
          required: true,
          required_for_closure: false,
          choices: [{ "name" => "test", "sla_timer" => "on", "status_id" => 7, "deleted" => false, "is_default" => false }],
          workspace_id: 1,
          visible_in_approvals_page: true
        }
    end

    it 'sets visible_in_portal to true for fields in PORTAL_VISIBLE_DEFAULT_CHANGE_FIELDS' do
      serialized_fields = controller.send(:serialize_fields, field_details)
      expect(serialized_fields[:field_options]['meta'][:visible_in_portal]).to be true
    end

    it 'sets visible_in_portal to false for fields not in PORTAL_VISIBLE_DEFAULT_CHANGE_FIELDS' do
      field_details[:field_type] = 'non_default_field'
      serialized_fields = controller.send(:serialize_fields, field_details)
      expect(serialized_fields[:field_options]['meta'][:visible_in_portal]).to be false
    end
  end
end
