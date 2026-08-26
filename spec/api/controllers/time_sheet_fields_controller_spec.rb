require 'spec_helper'

RSpec.describe TimeSheetFieldsController, type: :controller, v2_controller: true do
  include FormFieldTestHelper
  include TimeTrackingServiceHelper

  before do
    setup
    timesheet_form_setup
  end
  def field_class_name
    :time_sheet_field
  end
  def request_params
    { :version => "_", :format => :json }
  end
  def timesheet_form_setup
    @account.time_sheet_form.destroy if @account.time_sheet_form
    time_sheet_form = @account.build_time_sheet_form(:name => "Time Sheet Form".freeze, :fields => FormService::TimeSheetFields.get_default_fields)
    time_sheet_form.save!
  end
  it "index timesheet default fields" do
    get(:index, controller_params)
    assert_response(200)
    response = JSON.parse(@response.body)
    expect(FormService::TimeSheetFields.get_default_fields.map { |x| x[:name] }).to(eq(response["time_sheet_fields"].map { |x| x["name"] }))
  end
  it "index timesheet default fields with business agent" do
    begin
      (allow_any_instance_of(Account).to(receive(:business_agent_type_addon?).and_return(true))
      allow_any_instance_of(User).to(receive(:business_agent?).and_return(true))
      get(:index, controller_params)
      assert_response(200)
      response = JSON.parse(@response.body)
      expect(FormService::TimeSheetFields.get_default_fields.map { |x| x[:name] }).to(eq(response["time_sheet_fields"].map { |x| x["name"] })))
    ensure


    end
  end
  it "update timesheet default fields" do
    all_fields = timesheet_fields
    all_fields.detect { |x| (x[:name] == "note") }.merge!(:required => true)
    put(:update, construct_params(:time_sheet_field => all_fields.to_json))
    assert_response(200)
    updated_response = JSON.parse(@response.body)
    updated_field = updated_response["time_sheet_fields"].detect { |x| (x["name"] == "note") }
    expect(true).to(eq(updated_field["required"]))
  end
  it "create custom field" do
    create_opts = { :label => Faker::Name.name, :position => timesheet_fields.length, :type => 1004, :required => true }
    custom_field_hash = get_a_custom_field(create_opts)
    put(:update, construct_params(custom_field_hash))
    assert_response(200)
    updated_response = JSON.parse(@response.body)
    new_field = updated_response["time_sheet_fields"].detect do |x|
      (x["label"] == create_opts[:label])
    end
    expect(true).to(eq(new_field.present?))
    expect(create_opts[:type]).to(eq(new_field["type"]))
    expect(create_opts[:required]).to(eq(new_field["required"]))
  end
  it 'should calculate field count left for both text and url type when index is loaded with custom fields that has text or url' do
    Current.private_api = true
    allow_any_instance_of(User).to receive(:user_workspaces).with(:view_admin).and_return(@account.workspaces)
    allow_any_instance_of(TimeSheetFieldsController).to receive(:allowed_to_access?).and_return(true)
    create_custom_field(:string)
    get(:index, controller_params)
    assert_response(200)
    response = JSON.parse(@response.body)
    expect(response["meta"]["field_limit_by_type"]['custom_text']).to(eq(response["meta"]["field_limit_by_type"]['custom_url']))
    ensure
      set_public_api
  end
  it 'should calculate field count left for paragraph type when index is loaded with custom fields that has paragraph' do
    Current.private_api = true
    allow_any_instance_of(User).to receive(:user_workspaces).with(:view_admin).and_return(@account.workspaces)
    allow_any_instance_of(TimeSheetFieldsController).to receive(:allowed_to_access?).and_return(true)
    create_custom_field(:text)
    get(:index, controller_params)
    assert_response(200)
    response = JSON.parse(@response.body)
    expect(response["meta"]["field_limit_by_type"].include?('custom_paragraph')).to(eq(true))
    ensure
      set_public_api
  end

  it 'should calculate field count left for custom_big_number type in timesheet  when index is loaded with custom fields that has number field' do
    Current.private_api = true
    allow_any_instance_of(User).to receive(:user_workspaces).with(:view_admin).and_return(@account.workspaces)
    allow_any_instance_of(TimeSheetFieldsController).to receive(:allowed_to_access?).and_return(true)
    create_custom_field(:bigint)
    get(:index, controller_params)
    assert_response(200)
    response = JSON.parse(@response.body)
    expect(response["meta"].include?("field_limit_by_type")).to(eq(true))
  ensure
    set_public_api
  end
  it "custom default name" do
    create_opts = { :label => "\u0645\u0631\u062D\u0628\u0627", :position => timesheet_fields.length, :type => 1004, :required => true }
    custom_field_hash = get_a_custom_field(create_opts)
    put(:update, construct_params(custom_field_hash))
    assert_response(200)
    updated_response = JSON.parse(@response.body)
    new_field = updated_response["time_sheet_fields"].detect do |x|
      (x["label"] == create_opts[:label])
    end
    cf_field = updated_response["time_sheet_fields"].detect { |x| (x["name"] == "cf_") }
    expect(false).to(eq(cf_field.present?))
    expect(true).to(eq(new_field.present?))
    expect(create_opts[:type]).to(eq(new_field["type"]))
    expect(create_opts[:required]).to(eq(new_field["required"]))
  end
  it "update custom field" do
    create_opts = { :label => Faker::Name.name, :position => timesheet_fields.length, :type => 1004 }
    custom_field_hash = get_a_custom_field(create_opts)
    put(:update, construct_params(custom_field_hash))
    assert_response(200)
    all_fields = timesheet_fields
    update_opts = { :label => Faker::Name.name, :position => 1, :required => true }
    all_fields.detect { |x| (x[:label] == create_opts[:label]) }.merge!(update_opts)
    put(:update, construct_params(:time_sheet_field => all_fields.to_json))
    assert_response(200)
    updated_response = JSON.parse(@response.body)
    updated_field = updated_response["time_sheet_fields"].detect do |x|
      (x["label"] == update_opts[:label])
    end
    expect(true).to(eq(updated_field["required"]))
    expect(1).to(eq(updated_field["position"]))
  end
  it "delete custom field" do
    create_opts = { :label => Faker::Name.name, :position => timesheet_fields.length, :type => 1004, :dom_type => "number" }
    custom_field_hash = get_a_custom_field(create_opts)
    put(:update, construct_params(custom_field_hash))
    assert_response(200)
    all_fields = timesheet_fields
    all_fields.detect { |x| (x[:label] == create_opts[:label]) }.merge!(:deleted => true)
    put(:update, construct_params(:time_sheet_field => all_fields.to_json))
    assert_response(200)
    updated_response = JSON.parse(@response.body)
    deleted_field = updated_response["time_sheet_fields"].detect do |x|
      (x["label"] == create_opts[:label])
    end
    expect(false).to(eq(deleted_field.present?))
  end
  it "default field deletion" do
    all_fields = timesheet_fields
    all_fields.detect { |x| x[:name].eql?("note") }.merge!(:action => "delete")
    put(:update, construct_params(:time_sheet_field => all_fields.to_json))
    assert_response(200)
    form.reload
    all_fields = timesheet_fields
    note_field = all_fields.detect { |x| x[:name].eql?("note") }
    expect(true).to(eq(note_field.present?))
    expect(false).to(eq(note_field[:deleted]))
  end
  it "field limit check" do
    new_fields = []
    construct_field_limits(:time_sheet).each do |field|
      field[:field_limit].times do |_limit|
        (new_fields << construct_field_opts(:label => Faker::Name.name, :type => field[:type]))
      end
    end
    put(:update, construct_params(:time_sheet_field => new_fields.to_json))
    assert_response(400)
    error_msg = JSON.parse(@response.body)["message"]["error_msg"]
    expect(error_msg.join.include?("Max custom fields reached")).to(eq(true))
  end
  it "duplicate choice check" do
    choice_value = Faker::Name.name
    choice_opts = [{ :id => "1", :value => choice_value, :position => 1 }]
    create_opts = { :label => Faker::Name.name, :position => timesheet_fields.length, :type => 1003, :choices => choice_opts }
    custom_field_hash = get_a_custom_field(create_opts)
    put(:update, construct_params(custom_field_hash))
    assert_response(200)
    all_fields = timesheet_fields
    dropdown = all_fields.detect { |x| (x[:label] == create_opts[:label]) }
    dropdown[:choices] = dropdown[:choices].dup.push(:id => "2", :value => choice_value)
    put(:update, construct_params(:time_sheet_field => all_fields.to_json))
    assert_response(400)
    updated_response = JSON.parse(@response.body)
    error_msg = JSON.parse(@response.body)["message"]["error_msg"]
    expect(error_msg.join.include?("Duplicate choices are not allowed")).to(eq(true))
  end

  it 'should get field name with proper escaping script tags' do
    @account.features.custom_translations.create
    create_opts = { label: CGI.escapeHTML('<img src=x onerror=confirm()>'), placeholder: CGI.escapeHTML('<img src=x onerror=confirm()>'), position: timesheet_fields.length, type: 1004, field_options: ({ required_for_create: false, required_for_closure: false }) }
    custom_field_hash = get_a_custom_field(create_opts)
    put(:update, params: construct_params(custom_field_hash)[:params])
    assert_response(200)
    updated_response = JSON.parse(@response.body)
    new_field = updated_response['time_sheet_fields'].detect { |x| (x['label'] == create_opts[:label]) }
    expect(true).to(eq(new_field.present?))
    expect(create_opts[:placeholder]).to(eq(new_field['placeholder']))
    @account.features.custom_translations.destroy
  end

  context 'time sheet fields via time tracking service' do
    before(:each) do
      allow(WorkspaceStrategies::Helpers::TimeTracking).to receive(:fetch).and_call_original
      allow(WorkspaceStrategies::Helpers::TimeTracking).to receive(:fetch).with('advanced_time_tracking').and_return(true)
    end

    context 'private index api' do
      before(:each) do
        Current.private_api = true
      end

      context 'exception scenarios' do
        before(:each) do
          allow_any_instance_of(Account).to receive(:msp?).and_return(true)
        end

        it 'should fail to fetch time entry fields with 503' do
          allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_raise(Circuitbox::OpenCircuitError.new('time_tracking_service'))
          get :index, params: controller_params[:params]
          assert_response(503)
        end

        TimeTrackingServiceHelper::TT_ERROR_CODE_BY_STATUS.each_key do |status_code|
          it "should handle failures from service when tt fails with #{status_code}" do
            if status_code.eql?(400)
              error_response = { errors: [{ field: 'name', defaultMessage: 'invalid name' }] }.to_json
            else
              error_response = { error: 'tt_failure', message: 'Time tracking API failure' }.to_json
            end
            exception = RestClient::Exception.new(double('response', to_s: error_response, code: status_code))
            allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_raise(exception)
            allow(@controller).to(receive(:api_current_user).and_return(nil)) if status_code.eql?(401)

            get :index, params: controller_params[:params]
            assert_response(status_code)
          end
        end
      end

      context 'with msp mode and flag enabled' do
        before(:each) do
          allow_any_instance_of(Account).to receive(:msp?).and_return(true)
        end

        it 'should fetch time entry fields' do
          allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(msp_form_response)
          get :index, params: controller_params[:params]
          assert_response(200)
          response = JSON.parse(@response.body)
          expect(FormService::TimeSheetFields.msp_default_fields.to_set).to(eq(response['time_sheet_fields'].map { |x| x['name'] }.to_set))
        end

        it 'should fetch time entry fields with custom fields' do
          allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(msp_form_response_with_custom_fields)
          get :index, params: controller_params[:params]
          assert_response(200)
          response = JSON.parse(@response.body)
          expect(expected_form_fields_with_custom_fields.to_set).to(eq(response['time_sheet_fields'].map { |x| x['name'] }.to_set))
        end

        it 'should fetch dropdown fields with translated choices' do
          allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(translated_msp_form_response_with_custom_fields)
          allow(CustomTranslate).to receive(:label) do |arg|
            {
              'First Choice' => 'Translated First',
              'Translated Dropdown' => 'Translated Dropdown Label'
            }[arg] || arg
          end
          get :index, params: controller_params[:params]
          assert_response(200)
          response = JSON.parse(@response.body)
          dropdown_field = response['time_sheet_fields'].find { |field| field['name'] == 'translated_dropdown' }
          expect(dropdown_field['choices']).to eq([
            { 'id' => '1', 'value' => 'First Choice', 'translated_value' => 'Translated First' },
            { 'id' => '2', 'value' => 'Second Choice', 'translated_value' => 'Second Choice' }
          ])
        end

        it 'should fetch dropdown fields without choices' do
          allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(msp_form_response_with_custom_fields)
          get :index, params: controller_params[:params]
          assert_response(200)
          response = JSON.parse(@response.body)
          dropdown_field = response['time_sheet_fields'].find { |field| field['name'] == 'custom_dropdown_without_choices' }
          expect(dropdown_field).not_to be_nil
          expect(dropdown_field['choices']).to eq([]).or eq(nil)
        end

        it 'should fetch time entry fields without custom fields' do
          allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(msp_form_response)
          get :index, params: controller_params[:params]
          assert_response(200)
          response = JSON.parse(@response.body)
          expect(expected_form_fields_without_custom_fields.to_set).to(eq(response['time_sheet_fields'].map { |x| x['name'] }.to_set))
        end

        it 'should be able to handle empty time entry fields from tt service' do
          [nil, ''].each do |resp|
            allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(resp)
            get :index, params: controller_params[:params]
            assert_response(200)
            response = JSON.parse(@response.body)
            expect(response['time_sheet_fields']).to(eq([]))
            expect(response['meta']['field_limit_by_type']).to(eq({}))
          end
        end

        it 'returns the correct i18n translation for default dropdown choice' do
          I18n.backend.store_translations(:en, { helpdesk: { time_sheets: { form: { choices: { first_choice: 'Translated First Choice' }}}}})
          result = TimeTracking::Transformers::TimeEntryForm::PrivateApiTransformer.new.send(:default_translated_choice, 'First Choice')
          expect(result).to eq('Translated First Choice')
        end

        it 'returns i18n translation for remote_support dropdown' do
          I18n.backend.store_translations(:en, helpdesk: { time_sheets: { form: { choices: { remote_support: 'Remote Support' }}}})
          response = { time_tracking_form: { fields: [{ name: 'remote_support', type: 1003, default: true, deleted: false, visible: true, label: 'Remote', choices: [{ id: '1', value: 'remote_support' }] }] }, meta: {} }
          result = TimeTracking::Transformers::TimeEntryForm::PrivateApiTransformer.new(response, root: 'time_sheet_fields').call
          expect(result[:time_sheet_fields].first[:choices].first[:translated_value]).to eq('remote_support')
        end

        it 'translates default dropdown choices using default_translated_choice' do
          stub_const('TimeTracking::Transformers::TimeEntryForm::PrivateApiTransformer::DEFAULT_FIELD_CHOICES', ['Remote Support', 'Onsite'])
          response = {time_tracking_form: {fields: [{name: 'default_dropdown', type: 1003, default: true, deleted: false, visible: true, label: 'Support Type', choices: [{ id: '1', value: 'Remote Support' }, { id: '2', value: 'Onsite' }, { id: '3', value: 'Other' }]}]}, meta: {}}
          allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(response)
          allow_any_instance_of(TimeTracking::Transformers::TimeEntryForm::PrivateApiTransformer).to receive(:default_field?).and_return(true)
          allow_any_instance_of(TimeTracking::Transformers::TimeEntryForm::PrivateApiTransformer).to receive(:default_translated_choice) do |_, val|
            "translated_#{val}"
          end
          result = TimeTracking::Transformers::TimeEntryForm::PrivateApiTransformer.new(response, root: 'time_sheet_fields').call
          choices = result[:time_sheet_fields].first[:choices]
          expect(choices.find { |c| c[:value] == 'Remote Support' }[:translated_value]).to eq('translated_Remote Support')
          expect(choices.find { |c| c[:value] == 'Onsite' }[:translated_value]).to eq('translated_Onsite')
          expect(choices.find { |c| c[:value] == 'Other' }[:translated_value]).not_to start_with('translated_')
        end

        it 'sets translated labels for default fields via RequestTransformer' do
          stub_const('Helpdesk::TimeSheetFormField::FIELD_NAME_TO_TRANSLATION', {task_id: 'itil.time_sheets.form.task', workable_id: 'itil.time_sheets.form.task', user_id: 'helpdesk.time_sheets.form.agent'})
          allow(I18n).to receive(:t).with('itil.time_sheets.form.task').and_return('Task Label')
          allow(I18n).to receive(:t).with('helpdesk.time_sheets.form.agent').and_return('Agent Label')
          request_data = {
            fields: [
              { name: 'task_id', default: true, type: 1003 },
              { name: 'user_id', is_default_field: true, type: 1003 },
              { name: 'custom_field', default: false, type: 1004 }
            ]
          }
          transformer = TimeTracking::Transformers::TimeEntryForm::RequestTransformer.new(request_data)
          result = transformer.call
          workable_field = result[:fields].find { |field| field[:name] == 'workable_id' }
          user_field = result[:fields].find { |field| field[:name] == 'user_id' }
          custom_field = result[:fields].find { |field| field[:name] == 'custom_field' }
          expect(workable_field[:label]).to eq('Task Label')
          expect(user_field[:label]).to eq('Agent Label')
          expect(custom_field[:label]).to be_nil
        end

        it 'calls default_translated_label with field name as symbol for default fields' do
          stub_const('Helpdesk::TimeSheetFormField::FIELD_NAME_TO_TRANSLATION', {
            task_id: 'itil.time_sheets.form.task',
            workable_id: 'itil.time_sheets.form.task'
          })
          allow(I18n).to receive(:t).with('itil.time_sheets.form.task').and_return('Task')
          request_data = { fields: [{ name: 'task_id', default: true, type: 1003 }]}
          transformer = TimeTracking::Transformers::TimeEntryForm::RequestTransformer.new(request_data)
          expect(transformer).to receive(:default_translated_label).with(:workable_id).and_call_original
          transformer.call
        end

        it 'only sets labels when default_field? condition is true' do
          stub_const('Helpdesk::TimeSheetFormField::FIELD_NAME_TO_TRANSLATION', {
            task_id: 'itil.time_sheets.form.task',
            workable_id: 'itil.time_sheets.form.task',
            custom_field: 'custom.field.translation'
          })
          allow(I18n).to receive(:t).with('itil.time_sheets.form.task').and_return('Task')
          request_data = {fields: [{ name: 'task_id', default: true, type: 1003 }, { name: 'custom_field', type: 1004 }]}
          transformer = TimeTracking::Transformers::TimeEntryForm::RequestTransformer.new(request_data)
          result = transformer.call
          workable_field = result[:fields].find { |field| field[:name] == 'workable_id' }
          custom_field = result[:fields].find { |field| field[:name] == 'custom_field' }
          expect(workable_field[:label]).to eq('Task')
          expect(custom_field[:label]).to be_nil
        end
      end

      context 'with itsm mode and flag enabled' do
        before(:each) do
          allow_any_instance_of(Account).to receive(:msp?).and_return(false)
          allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(esm_form_response)
        end

        it 'should fetch time entry fields' do
          get :index, params: controller_params[:params]
          assert_response(200)
          response = JSON.parse(@response.body)
          expect(FormService::TimeSheetFields.esm_default_fields.to_set).to(eq(response['time_sheet_fields'].map { |x| x['name'] }.to_set))
        end
      end
    end

    context 'private update api' do
      before(:each) do
        Current.private_api = true
      end

      context 'with msp mode and flag enabled' do
        before(:each) do
          allow_any_instance_of(Account).to receive(:msp?).and_return(true)
          allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(msp_form_response)
        end

        it 'should update time entry fields' do
          put :update, params: construct_params(update_msp_def_params)[:params]
          assert_response(200)
          response = JSON.parse(@response.body)
          expect(FormService::TimeSheetFields.msp_default_fields.to_set).to(eq(response['time_sheet_fields'].map { |x| x['name'] }.to_set))
        end

        it 'uses RequestTransformer to set translated labels on default fields during update' do
          stub_const('Helpdesk::TimeSheetFormField::FIELD_NAME_TO_TRANSLATION', {
            task_id: 'itil.time_sheets.form.task',
            workable_id: 'itil.time_sheets.form.task'
          })
          allow(I18n).to receive(:t).with('itil.time_sheets.form.task').and_return('Task')
          request_transformer_spy = spy('RequestTransformer')
          allow(TimeTracking::Transformers::TimeEntryForm::RequestTransformer).to receive(:new).and_return(request_transformer_spy)
          allow(request_transformer_spy).to receive(:call).and_return({ fields: [{ name: 'workable_id', default: true, type: 1003, label: 'Task' }]})
          service_response = {time_tracking_form: {fields: [{ name: 'workable_id', default: true, type: 1003 }]}, meta: {}}
          allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(service_response.to_json)
          put :update, params: construct_params(update_msp_def_params)[:params]
          assert_response(200)
          expect(request_transformer_spy).to have_received(:call)
        end
      end
    end

    context 'public index api' do
      before(:each) do
        set_public_api
      end

      context 'with msp mode and flag enabled' do
        before(:each) do
          allow_any_instance_of(Account).to receive(:msp?).and_return(true)
          allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(msp_form_response)
        end

        it 'should fetch time entry fields' do
          get :index, params: controller_params[:params]
          assert_response(200)
          response = JSON.parse(@response.body)
          expect(FormService::TimeSheetFields.msp_default_fields.to_set).to(eq(response['time_sheet_fields'].map { |x| x['name'] }.to_set))
        end

        it 'should be able to handle empty time entry fields from tt service' do
          [nil, ''].each do |resp|
            allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(resp)
            get :index, params: controller_params[:params]
            assert_response(200)
            response = JSON.parse(@response.body)
            expect(response['time_sheet_fields']).to(eq([]))
            expect(response['meta']).to(eq(nil))
          end
        end
      end

      context 'with itsm mode and flag enabled' do
        before(:each) do
          allow_any_instance_of(Account).to receive(:msp?).and_return(false)
          allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(esm_form_response)
        end

        it 'should fetch time entry fields' do
          get :index, params: controller_params[:params]
          assert_response(200)
          response = JSON.parse(@response.body)
          expect(FormService::TimeSheetFields.esm_default_fields.to_set).to(eq(response['time_sheet_fields'].map { |x| x['name'] }.to_set))
        end
      end
    end
  end

  def timesheet_fields
    Helpdesk::TimeSheetFormFieldBlueprint.render_as_hash(Account.current.time_sheet_form.active_fields, :view => :private_api)
  end

  def form
    Account.current.time_sheet_form
  end
  def field_class
    Helpdesk::TimeSheetFormField
  end
end
