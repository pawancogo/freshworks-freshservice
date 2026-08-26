# frozen_string_literal: true

require_relative('../../../spec_helper')
include SupervisorRuleTestHelper # rubocop:disable Cop/CopDisableFinder, Style/MixinUsage

RSpec.describe InstanceManagement::Modules::SupervisorRuleConfiguration, instance_management: true do
  include InstanceManagement::Modules::Helpers::SupervisorRuleImportHelper
  include AutomationsHelper

  let(:mod) { InstanceManagement::Modules::SupervisorRuleConfiguration.new }
  let(:sr) { VaRule.new }
  before_all do
    Workspace.first.make_current
  end

  it_should_behave_like :ConfigurationActions, { module_name: 'SupervisorRuleConfiguration', _partial_status: false, _dependencies: false, global: true }

  before do
    allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:configuration_allowed?).and_return(true)
  end

  describe '#scoper' do
    before_all do
      Workspace.current.ws_supervisor_rules.map(&:destroy)
    end

    it 'returns the supervisor rules ordered by position' do
      rule = create_supervisor_rule({ account_id: Account.current.id })
      rule.position = 2
      rule.save
      rule2 = create_supervisor_rule({ account_id: Account.current.id })
      rule2.position = 1
      rule2.save
      expect(mod.scoper).to eq([rule2, rule])
      rule.destroy
      rule2.destroy
    end
  end

  describe '#export' do
    it 'renders the model as a hash with the correct view' do
      rendered_hash = {
        name: 'IT rules with few scenarios',
        description: '',
        match_type: 'all',
        filter_data: [
          { name: 'lf_it_dropdown_with_property',
            field_type:'custom_lookup',
            getter: 'lookup_fields',
            operator: 'includes_any',
            value: ['2']
          }
        ],
        action_data: [
          {name:'lf_it_dropdown_with_property', field_type: 'custom_lookup', setter: 'update_to_lf', value: '1'}
        ],
        rule_type: 3,
        active: true,
        position: 4
      }
      rule = double('VaRule', name: 'IT rules with few scenarios', rule_type: 3)
      allow(VaRuleBlueprint).to receive(:render_as_hash).with(rule, view: :config_export).and_return(rendered_hash)

      expect(mod.export(rule)).to eq(rendered_hash)
    end
  end

  it 'should check if resolve_rule_components is called' do
    allow(mod).to receive(:resolve_rule_components)
    allow(sr).to receive(:save!)
    mod.import(sr, nil, {})

    expect(mod).to have_received(:resolve_rule_components).exactly(2).times
  end

  it 'should check if dropdown field is resolved' do
    model_hash = [{
                    "name": "msf_dropdown",
                    "field_type": "custom_multi_select_dropdown",
                    "getter": "multi_select_fields",
                    "operator": "includes_any",
                    "value": %w[msf_dropdown::second_choice msf_dropdown::third_choice]
                  }, { based_on: 2 }]
    choice_obj1_name = model_hash[0][:value][0]
    choice_obj2_name = model_hash[0][:value][1]
    field_obj = field_object(find_field(TICKET_FIELDS, model_hash[0][:name]))
    choice_obj1 = picklist_object(find_field(PICKLIST_FIELDS, choice_obj1_name))
    choice_obj2 = picklist_object(find_field(PICKLIST_FIELDS, choice_obj2_name))
    allow(mod).to(receive(:fields_list).and_return([field_obj]))
    allow(field_obj).to(receive(:field_type).and_return("custom_multi_select_dropdown"))
    allow(mod).to(receive(:resolve).with(:TicketPicklistConfiguration, choice_obj1_name).and_return(34))
    allow(mod).to(receive(:resolve).with(:TicketPicklistConfiguration, choice_obj2_name).and_return(35))
    allow(mod).to(receive(:resolve).with(:TicketFieldConfiguration, 'msf_dropdown').and_return(field_obj.id))
    allow(field_obj).to(receive(:picklist_values).and_return(choice_obj1))
    allow(choice_obj1).to(receive(:find).with(34).and_return(choice_obj1))
    allow(choice_obj1).to(receive(:find).with(35).and_return(choice_obj2))
    allow(field_obj).to(receive(:multi_select_field?).and_return(true))
    res = mod.resolve_rule_components(model_hash, false, :condition)
    expected = [{ name: "mstf_01", field_type: "custom_multi_select_dropdown", getter: "multi_select_fields",
                  operator: "includes_any", value: %w[24 25] }, { based_on: 2 }]
    expect(res).to(eq(expected))
  end

  it 'should check if nested field is resolved' do
    model_hash = [{
                    "name": "first_level",
                    "field_type": "nested_field",
                    "operator": "is",
                    "value": "category 1",
                    "rule_type": "nested_rule",
                    "nested_rules": [
                      {
                        "name": "first_level::second_level",
                        "value": "subcategory 2"
                      },
                      {
                        "name": "first_level::third_level",
                        "value": "item 2"
                      }
                    ]
                  }]
    f_obj1_name = model_hash.first[:nested_rules][0][:name]
    f_obj2_name = model_hash.first[:nested_rules][1][:name]
    field_obj = field_object(find_field(TICKET_FIELDS, model_hash[0][:name]))
    field_obj1 = field_object(find_field(TICKET_FIELDS, f_obj1_name))
    field_obj2 = field_object(find_field(TICKET_FIELDS, f_obj2_name))
    allow(field_obj).to(receive(:field_type).and_return("nested_field"))
    allow(field_obj1).to(receive(:field_type).and_return("nested_child"))
    allow(field_obj2).to(receive(:field_type).and_return("nested_child"))
    allow(mod).to(receive(:resolve).with(:TicketFieldConfiguration, 'first_level').and_return(field_obj.id))
    allow(mod).to(receive(:resolve).with(:TicketFieldConfiguration, 'first_level::second_level').and_return(field_obj1.id))
    allow(mod).to(receive(:resolve).with(:TicketFieldConfiguration, 'first_level::third_level').and_return(field_obj2.id))
    allow(mod).to(receive(:fields_list).and_return([field_obj, field_obj1, field_obj2]))
    res = mod.resolve_rule_components(model_hash, false, :condition)
    expected = [{ name: "first_level_1", field_type: "nested_field", operator: "is", value: "category 1",
                  rule_type: "nested_rule", nested_rules: [{ name: "second_level_1", value: "subcategory 2" },
                                                           { name: "third_level_1", value: "item 2" }]}]
    expect(res).to(eq(expected))
  end

  it "should check if lookupfield is resolved" do
    model_hash = [{
                    "name": "msf_multipledrpdn_lookup",
                    "field_type": "custom_multi_lookup",
                    "getter": "multi_select_fields",
                    "operator": "includes_any",
                    "value": %w[sales hr]
                  }]
    data_source = :"Itil::Department"
    datasoure_obj = ActiveRecord::Base.const_get(data_source.to_s).new.safe_send(:configuration_name)
    choice1_name = model_hash[0][:value][0]
    choice2_name = model_hash[0][:value][1]
    field_obj = field_object(find_field(SupervisorRuleTestHelper::TICKET_FIELDS, model_hash[0][:name]))
    allow(field_obj).to(receive(:data_source).and_return(6))
    allow(mod).to(receive(:fields_list).and_return([field_obj]))
    allow(field_obj).to(receive(:field_type).and_return('custom_multi_lookup'))
    allow(mod).to(receive(:resolve).with(:TicketFieldConfiguration, 'msf_multipledrpdn_lookup').and_return(field_obj.id))
    allow(mod).to(receive(:resolve).with(datasoure_obj, choice1_name).and_return('2'))
    allow(mod).to(receive(:resolve).with(datasoure_obj, choice2_name).and_return('5'))
    res = mod.resolve_rule_components(model_hash, false, :condition)
    expected = [{ name: "mstf_04", field_type: "custom_multi_lookup", getter: "multi_select_fields",
                  operator: "includes_any", value: %w[2 5] }]
    expect(res).to(eq(expected))
  end

  it 'should check if task action is resolved' do
    model_hash = [{
                    "name": "add_task",
                    "identity": "add_task10",
                    "workspace_id": "it:it",
                    "add_task10": "this is a task",
                    "note": "this is a note",
                    "group_belongs": "capacity_management_team",
                    "assign_to": "sample_freshservice_com",
                    "notify_before": "0",
                    "due_in": "1800",
                    "custom_field": {
                      "cf_textfield": "sampletest",
                      "cf_paragraph_field": "samplernparagraph",
                      "cf_checkbox": "true",
                      "cf_number": "344333",
                      "cf_dropdown": "cf_dropdown::val2",
                      "cf_decimal": "5033.98",
                      "cf_url": "http://yopmail.com",
                      "cf_date": "2024-10-03 00:00:00"
                    }
                  }]
    task_field_obj = task_field_object(SupervisorRuleTestHelper::TASK_FIELD)
    choice_obj = choice_objs(SupervisorRuleTestHelper::CHOICE_FIELDS)
    allow(mod).to(receive(:resolve).with(:UserConfiguration, model_hash[0][:assign_to]).and_return("1"))
    allow(mod).to(receive(:resolve).with(:AgentGroupConfiguration, model_hash[0][:group_belongs]).and_return("27"))
    allow(Task::TaskFormHelper).to(receive(:task_form_fields).and_return([task_field_obj]))
    allow(mod).to(receive(:fields_list).and_return([task_field_obj]))
    allow(task_field_obj).to(receive(:field_type).and_return(:custom_dropdown))
    allow(task_field_obj).to(receive(:choices).and_return(choice_obj))
    res = mod.resolve_rule_components(model_hash, false, :action)
    expected = [{ name: "add_task", identity: "add_task10", workspace_id: "2", add_task10: "this is a task",
                  note: "this is a note", group_belongs: "27", assign_to: "1", notify_before: "0",
                  due_in: "1800", custom_field: { cf_dropdown: "2" } }]
    expect(res).to(eq(expected))
  end

  it 'should check if send_email_to_agent action is resolved' do
    model_hash = [{
                    "name": "send_email_to_agent",
                    "email_to": "sample_freshservice_com",
                    "email_subject": "email to agent",
                    "email_body": "<p>this is a test message</p>rn"
                  }]
    allow(mod).to(receive(:resolve).and_return("1"))
    res = mod.resolve_rule_components(model_hash, false, :action)
    expected = [{ name: "send_email_to_agent", email_to: "1", email_subject: "email to agent", email_body: "<p>this is a test message</p>rn" }]
    expect(res).to(eq(expected))
  end

  it 'should check if send_email_to_group action is resolved' do
    model_hash = [{
                    "name": "send_email_to_group",
                    "email_to": "capacity_management_team",
                    "email_subject": "email to grouo",
                    "email_body": "<p>this is a test message</p>rn"
                  }]
    allow(mod).to(receive(:resolve).and_return("11"))
    res = mod.resolve_rule_components(model_hash, false, :action)
    expected = [{ name: 'send_email_to_group', email_to: '11', email_subject: 'email to grouo', email_body: '<p>this is a test message</p>rn' }]
    expect(res).to(eq(expected))
  end

  it 'should check if send_email_to_requester action is resolved' do
    model_hash = [{
                    "name": "send_email_to_requester",
                    "email_from": "capacity_management_team",
                    "email_subject": "email to requester",
                    "email_body": "<p>this is a test message</p>rn"
                  }]
    allow(mod).to(receive(:resolve).and_return("1"))
    res = mod.resolve_rule_components(model_hash, false, :action)
    expected = [{ name: 'send_email_to_requester', email_from: '1', email_subject: 'email to requester', email_body: '<p>this is a test message</p>rn' }]
    expect(res).to(eq(expected))
  end

  it 'should check if source field is resolved' do
    model_hash = [{
                    "name": "source",
                    "operator": "is",
                    "value": "phone"
                  }]
    res = mod.resolve_rule_components(model_hash, false, :condition)
    expected = [{ name: 'source', operator: 'is', value: '3' }]
    expect(res).to(eq(expected))
  end

  it 'should check if status is resolved' do
    model_hash = [{
                    "name": "status",
                    "operator": "is_not",
                    "value": "pending"
                  }]
    res = mod.resolve_rule_components(model_hash, false, :condition)
    expected = [{ name: 'status', operator: 'is_not', value: '3' }]
    expect(res).to(eq(expected))
  end

  it 'should handle nil when resolve returns nil' do
    model_hash = [{
                    "name": "msf_dropdown",
                    "field_type": "custom_multi_select_dropdown",
                    "getter": "multi_select_fields",
                    "operator": "includes_any",
                    "value": [
                      "msf_dropdown::second_choice",
                      "msf_dropdown::third_choice"
                    ]
                  }]
    field_obj = field_object(find_field(TICKET_FIELDS, model_hash[0][:name]))
    allow(mod).to(receive(:fields_list).and_return([field_obj]))
    allow(field_obj).to(receive(:field_type).and_return("custom_multi_select_dropdown"))
    allow(mod).to(receive(:resolve)).with(:TicketFieldConfiguration, 'msf_dropdown').and_return(field_obj.id)
    allow(mod).to(receive(:resolve)).with(:TicketPicklistConfiguration, "msf_dropdown::second_choice").and_return(nil)
    allow(mod).to(receive(:resolve)).with(:TicketPicklistConfiguration, "msf_dropdown::third_choice").and_return(nil)
    res = mod.resolve_rule_components(model_hash, false, :condition)
    p res
    expected = [{ name: 'mstf_01', field_type: 'custom_multi_select_dropdown', getter: 'multi_select_fields',
                  operator: 'includes_any', value: [nil, nil] }]
    expect(res).to(eq(expected))
  end

  it 'should not resolve if value is 0' do
    model_hash = [{
                    "name": "add_task",
                    "identity": "add_task10",
                    "workspace_id": "it:it",
                    "add_task10": "this is a task",
                    "note": "this is a note",
                    "group_belongs": "0",
                    "assign_to": "0",
                    "notify_before": "0",
                    "due_in": "1800",
                    "custom_field": {
                      "cf_textfield": "sampletest",
                      "cf_paragraph_field": "samplernparagraph",
                      "cf_checkbox": "true",
                      "cf_number": "344333",
                      "cf_dropdown": "0",
                      "cf_decimal": "5033.98",
                      "cf_url": "http://yopmail.com",
                      "cf_date": "2024-10-03 00:00:00"
                    }
                  }]
    task_field_obj = task_field_object(TASK_FIELD)
    choice_obj = choice_objs(CHOICE_FIELDS)
    allow(mod).to(receive(:resolve).with(:UserConfiguration, model_hash[0][:assign_to]).and_return("1"))
    allow(mod).to(receive(:resolve).and_call_original)
    allow(Task::TaskFormHelper).to(receive(:task_form_fields).and_return([task_field_obj]))
    allow(mod).to(receive(:fields_list).and_return([task_field_obj]))
    allow(task_field_obj).to(receive(:field_type).and_return(:custom_dropdown))
    allow(task_field_obj).to(receive(:choices).and_return(choice_obj))
    res = mod.resolve_rule_components(model_hash, false, :action)
    expected = [{ name: 'add_task', identity: 'add_task10', workspace_id: '2', add_task10: 'this is a task',
                  note: 'this is a note', group_belongs: '0', assign_to: '0', notify_before: '0',
                  due_in: '1800', custom_field: { cf_dropdown: '0' }
                }]
    expect(res).to(eq(expected))
  end

  it 'should check if field name is returned if field type is not valid' do
    task_field_obj = task_field_object(TASK_FIELD)
    allow(subject).to(receive(:fields_list).and_return([task_field_obj]))
    allow(task_field_obj).to(receive(:field_type).and_return(:lookup))
    res = subject.resolve_field_value("2", "cf_dropdown")
    expect(res).to(eq("2"))
  end

  it 'should check if field name is returned if field type is not present' do
    res = resolve_component_field_name("cf_dropdown", nil, :condition, false)
    expect(res).to(eq("cf_dropdown"))
  end

  def mock_import_components
    allow(subject).to(receive(:resolve_rule_components))
    allow(subject).to(receive(:selective_sync?).and_return(true))
    allow(sr).to(receive(:save!))
    allow(sr).to(receive(:assign_attributes))
    allow(subject).to(receive(:import_result))
  end

  it 'should append position if it is selective sync' do
    mock_import_components
    subject.import(sr, nil, {})
    position = subject.scoper.active.last&.position || 0
    position += 1
    expect(sr).to(have_received(:assign_attributes).with({ position: position }))
  end

  it 'should update position as 1 if position is nil it is selective sync' do
    mock_import_components
    allow(subject).to receive_message_chain(:scoper, :active, :last, :position).and_return(nil)

    subject.import(sr, nil, {})
    expect(sr).to(have_received(:assign_attributes).with({ position: 1 }))
  end

  it 'should update position as 1 if there is no existing supervisor rule' do
    mock_import_components
    allow(subject).to receive_message_chain(:scoper, :active, :last).and_return(nil)

    subject.import(sr, nil, {})
    expect(sr).to(have_received(:assign_attributes).with({ position: 1 }))
  end

  it 'should return the field value if no conditions match while resolving api name' do
    field_obj = field_object(find_field(TICKET_FIELDS, 'msf_dropdown'))
    allow(subject).to(receive(:fields_list).and_return([field_obj]))
    res = subject.resolve_value_from_api_name('sample_1', 'mstf', false)
    expect(res).to(eq("sample_1"))
  end

  it 'should check if default category is resolved' do
    model_hash = [{
      "name": "category",
      "field_type": "default_category",
      "operator": "is",
      "value": "Software",
      "rule_type": "nested_rule",
      "nested_rules": [
        {
          "name": "sub-category",
          "value": "MS Office"
        },
        {
          "name": "item_category",
          "value": ""
        }
      ]
    }]
    allow(subject).to(receive(:resolve_nested_fields))
    allow(subject).to(receive(:resolve_value))
    allow(subject).to(receive(:resolve_component_field_name))
    subject.resolve_rule_components(model_hash, false, :action)
  end

  let(:model) { double('VaRule', rule_type: 3, workspace_id: 1, id: 123) }

  describe '#construct_hyperlink' do
    it 'constructs the correct hyperlink with valid model' do
      result = mod.send(:construct_hyperlink, model)
      expect(result).to eq('/ws/1/admin/supervisor_rules/123/edit')
    end
  end

  describe '#fallback_url' do
    it 'constructs the correct fallback URL with valid workspace_id' do
      result = mod.send(:fallback_url, 1)
      expect(result).to eq('/ws/1/admin/supervisor_rules')
    end

    it 'handles nil workspace_id gracefully' do
      result = mod.send(:fallback_url, nil)
      expect(result).to eq('/ws//admin/supervisor_rules')
    end
  end

  it 'should resolve Add Note action with inline images' do
    src_url = "https://attachment.#{AppConfig[:base_domain][Rails.env]}/inline/attachment?token=eyJ0eXAiOiJKV1QiLCJhbGciOiJIUzI1NiJ9.eyJpZCI6MiwiZG9tYWluIjoibG9jYWxob3N0LmZyZXNoc2VydmljZS1kZXYuY29tIiwidHlwZSI6MX0.oOpUDxx8v_eS3ICgUvPl4_nTR81qKW4tnjg6-e1CgHs"
    target_url = "https://attachment.#{AppConfig[:base_domain][Rails.env]}/inline/attachment?token=#{Faker::Lorem.characters(number: 50)}"
    export = {
      name: 'add_comment',
      comment: "<p><b><span style=\"background-color: rgb(255, 255, 0);\">#{Faker::Lorem.characters(number: 50)}</span></b></p><p><b><span style=\"background-color: rgb(255, 255, 0);\"><br></span></b></p><p><b><span style=\"background-color: rgb(255, 255, 0);\"></span></b></p><p><b>"\
        "<img style=\"cursor: default;\" data-store-type=\"1\" data-id=\"2\" class=\"inline-image\" src=\"#{src_url}\"></b></p><b><br></b><p></p>\r\n",
      inline_images: {
        src_url => {
          attachable_type: 'Tickets Image Upload',
          content_content_type: 'image/png',
          content_file_name: "#{Faker::Lorem.characters(number: 10)}.png",
          content_file_size: Faker::Number.number(digits: 5),
          description: 'private',
          id: Faker::Number.number(digits: 5),
        }
      }
    }
    att = Account.current.attachments.new
    allow_any_instance_of(Account.current.attachments.class).to receive(:create).and_return(att)
    allow(att).to receive(:inline_url).and_return(target_url)

    mod.safe_send(:resolve_add_comment, export)

    expect(export.key?(:inline_images)).to be_falsey
    expect(export[:comment].include?(target_url)).to be_truthy
  end

  private

  def successful_import_model
    create_sv_rule({ account_id: Account.current.id })
  end

  def expected_keys
    %i(name description match_type filter_data action_data rule_type active position)
  end

  def new_model_data_from_source
    create_sv_rule({ account_id: Account.current.id })
  end

  def model_for_api_name(name = nil)
    create_sv_rule({ account_id: Account.current.id, name: name })
  end

  def create_sv_rule(params = {})
    name = params[:name] || "created by #{Faker::Name.name}"
    va_rule = FactoryBot.build(:va_rule, name: name, description: "#{name} description",
                             action_data: [{ name: 'priority', value: '3'}],
                             filter_data: [{ name: 'ticket_type', operator: 'is', value: 'Question' }],
                             rule_type: Va::Config::SUPERVISOR_RULE,
                             workspace_id: Workspace.current.display_id)
    va_rule.save(validate: true)
    va_rule
  end

  def model_scoper
    VaRule.where(rule_type: Va::Config::SUPERVISOR_RULE, workspace_id: Workspace.current.display_id)
  end
end
