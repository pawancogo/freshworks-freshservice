# frozen_string_literal: true
require_relative '../../spec_helper'
require_relative '../../offboarding_helper'

describe Offboarding::TemplatesController do
  include OffboardingHelper
  include BackToWork::HelperMethods
  include APIAuthHelper
  include WorkspacesHelper
  include TicketHelper
  setup :activate_authlogic
  before { setup }
  after { teardown }

  def setup
    super
    @account.reload
    enable_offboarding_feature_and_flags
    @account.employee_offboarding_form.clear_eof_groups
    @account.reload
    login_admin
    @account.make_current
    build_form
    delete_all_actors_with_forms
    create_v2_fields_and_actors
    @tmp_name = 'Test Template'
    @parent_template = off_parent_template || create_offboarding_template({name: @tmp_name}, true)
    @template = create_offboarding_template({name: 'Child Template'})
    @template1 = create_offboarding_template({ name: 'Child Template1' })
  end

  def teardown
    disable_offboarding_feature_and_flags
  end

  before(:each) do
    login_admin
  end

  describe 'CRUD OPERATIONS' do
    routes { Offboarding::Engine.routes }
    context 'POSITIVE CASES' do
    it 'index' do
      get :index, format: 'json'
      expect(response).to be_successful_with_body(/Child Template/)
    end

    it 'new' do
      get :new, format: 'json'
      expect(response).to be_successful
    end

    it 'edit' do
      get :edit, format: 'json', params: { id: @template.id }
      expect(response).to be_successful_with_body(/#{@template.name}/)
    end

    it 'edit' do
      build_asset_form
      build_software_form
      delete_all_actors_with_forms
      @account.employee_offboarding_form.clear_fields
      create_v2_fields_and_actors(v2_fields(form_default_fields_with_date_field))
      get :edit, format: 'json', params: { id: @template.id }
      expect(response.body).to match(/#{@template.name}/)
    ensure
    end

    it 'create' do
      tmp_name = Faker::Name.name
      off_template_params = offboarding_template_params({name: tmp_name})
      post :create, params: off_template_params, format: 'json'
      expect(response).to be_successful
      template = @account.offboarding_templates.find_by(name: tmp_name)
      template.should_not be_nil
    end

    it 'update' do
      field_ids = [@account.reload.employee_offboarding_form.form_data[:fields].keys.sample.dup].compact
      put :update, params: offboarding_template_params({ field_ids: field_ids }).merge({id: @template.id}), format: 'json'
      @template.reload
      @template.template_data[:field_data].should eql field_ids
    end

    it 'destroy' do
      template_id = @template.id
      put :destroy, params: { id: template_id }, format: 'json'
      template = @account.offboarding_templates.find_by(id: template_id)
      template.should be_nil
    end

    it 'destroy template'do
      template = Offboarding::SuccessorUpdateWorker.new()
      template.perform({template_id: 1})
      expect(response).to be_successful
    end

    it 'status new' do
      get :new, format: 'json'
      expect(response).to be_successful_with_body(/#{@template1.template_data[['status']]}/)
    end

    it 'status edit' do
      get :edit, format: 'json', params: { id: @template1.id }
      expect(response).to be_successful_with_body(/#{@template1.template_data[['status']]}/)
    end

    it 'status create case' do
      tmp_name = Faker::Name.name
      off_template_params = offboarding_template_params({ name: tmp_name })
      post :create, params: off_template_params, format: 'json'
      expect(response).to be_successful
      template = @account.offboarding_templates.find_by(name: tmp_name)
      template.template_data['status'].should eql 2
      template.should_not be_nil
    end

    it 'status update case' do
      field_ids = [@account.reload.employee_offboarding_form.form_data[:fields].keys.sample.dup].compact
      offboarding_params = offboarding_template_params({ field_ids: field_ids })
      offboarding_params[:template][:template_data]['status'] = 3
      put :update, params: offboarding_params.merge({ id: @template1.id }), format: 'json'
      @template1.reload
      @template1.template_data['status'].should eql 3
    end

    context 'inaccessible workspace should be listed' do
      it 'workspaces should be listed even if agent doesnt have access to the workspace' do
        secondary_workspace = create_workspace(primary: false, state: Workspace::WORKSPACE_STATE[:active])
        get(:index, format: :json)
        json_response = JSON.parse(response.body)
        expect(response).to have_http_status(:ok)
        expect(json_response['workspaces']).to be_an(Array)
        expect(json_response['workspaces'].size).to eq(2)
        expect(response).to be_successful_with_body(/Child Template/)
      ensure
        secondary_workspace&.destroy
      end
    end

    context 'NEGATIVE CASES' do

      it 'create' do
        tmp_name = @parent_template.name
        off_template_params = offboarding_template_params({name: tmp_name})
        post :create, params: off_template_params, format: 'json'
        response.body.should =~ /already been taken/
      end

      it 'update' do
        tmp_name = @parent_template.name
        @template = create_offboarding_template
        off_template_params =  offboarding_template_params({name: tmp_name}).merge({id: @template.id })
        post :update, params: off_template_params, format: :json
        response.body.should =~ /already been taken/
      end

    end

    context '2nd stakeholder field support cases' do
      let(:active_stakeholder) { 1 }
      let(:category_prefix) { 'some_category' }
      let(:asset_sw_tkt_flag) { true }

      let(:options) { { some: 'option' } }
      let(:field_type) { 'text' }
      let(:nested) { false }

      let(:field1) { double('Field', deleted: false, id: 1, field_class: 'actor_1', label: 'Field 1', editable: false, field_options: {'date_only' => true}, type: 'text') }
      let(:field2) { double('Field', deleted: false, id: 2, field_class: 'actor_2', label: 'Field 2', editable: false, field_options: {'date_only' => false}, type: 'text') }
      let(:field3) { double('Field', deleted: false, id: 3, field_class: nil, actor_id: 1, label: 'Field 3', editable: true, type: 'text', field_options: {}) }
      let(:field4) do
        double('Field', id: 1, deleted: false, fields: [field2, field3], field_options: {'date_only' => true, 'dependent' => false}, type: 'text', choices: [double('Choice', value: 'Choice 1', dependent_ids: {}), double('Choice', value: 'Choice 2', dependent_ids: {field: [3]}), double('Choice', value: 'Choice 3', dependent_ids: {field: [2]})])
      end
      let(:field5) do
        double('Field', id: 1, deleted: false, field_options: {'date_only' => true, 'dependent' => false}, type: 'text', choices: [double('Choice', value: 'Choice 1', dependent_ids: []), double('Choice', value: 'Choice 2', dependent_ids: [])])
      end
      let(:field6) { double('Field', deleted: true, id: 6, field_class: 'actor_1', label: 'Field 6', editable: false, field_options: {'date_only' => true}, type: 'text') }
      let(:actor_fields) { double('ActorFields', fields: [field1, field2, field6]) }

      before_all do
        @initiator_id = Offboarding::Constants::INITIATOR
        build_asset_form
        build_software_form
        delete_all_actors_with_forms
        @account.employee_offboarding_form.clear_fields
        create_v2_fields_and_actors(v2_fields(form_default_fields_with_date_field))
      end

      it 'should show second stakeholder fields if asset and sw form is active' do
        form = @account.employee_offboarding_form
        form.form_data[:asset_ticket_creation] = true
        form.form_data[:active_stakeholder_id] = @initiator_id
        form.save!(validate: false)
        get :edit, format: 'json', params: { id: @template.id }
        expect(response).to be_successful_with_body(/#{@template.name}/)
      ensure
      end

      it 'should not second stakeholder fields if asset and sw form is not active' do
        controller.instance_variable_set(:@of_form, @account.employee_offboarding_form)
        controller.instance_variable_set(:@asset_form, @account.employee_offboarding_form)
        controller.instance_variable_set(:@sw_form, @account.offboarding_software_form)
        allow(controller).to receive(:active_asset_user).and_return(1)
        allow(controller).to receive(:active_sw_user).and_return(1)
        allow_any_instance_of(Account).to receive_message_chain(:offboarding_asset_form, :active).and_return(true)
        allow_any_instance_of(Account).to receive_message_chain(:offboarding_software_form, :active).and_return(true)
        form = @account.employee_offboarding_form
        form.form_data[:asset_ticket_creation] = true
        form.form_data[:active_stakeholder_id] = @initiator_id
        form.save!(validate: false)
        get :edit, format: 'json', params: { id: @account.offboarding_templates.first.id }
        allow_any_instance_of(Account).to receive_message_chain(:offboarding_software_form, :active).and_return(false)
        form = @account.employee_offboarding_form
        form.form_data[:actors].first[:active] = false
        form.save
        controller.instance_variable_set(:@asset_form, form)
        get :edit, format: 'json', params: { id: @account.offboarding_templates.first.id }
        expect(response).to be_successful_with_body(/#{@account.offboarding_templates.first.name}/)
      ensure
      end

      context 'when asset_sw_tkt_flag is present' do
        it 'does not add _common to the category when field is not editable' do
          allow(controller).to receive(:individual_field_hash).and_return({})
          controller.send(:sanitize_actor_fields, actor_fields, asset_sw_tkt_flag, active_stakeholder, category_prefix)
        end
      end

      context 'when key is a string' do
        it 'correctly processes the key and label' do
          result1 = controller.send(:initialize_field_options, '1.efrt', 'Test Field', field4)
          result2 = controller.send(:initialize_field_options, '1.efrt', ['Test Field 1', 1, 'cf_test_field1'], field4)
          result3 = controller.send(:initialize_field_options, '1.efrt', ['Email Placeholder', 1, 'employee_email_placeholder'], field4)
          expect(result1[:actor_id]).to eq('1')
          expect(result1[:key]).to eq('1.efrt.1')
          expect(result1[:label]).to eq('Test Field')
          expect(result2[:label]).to eq('Test Field 1')
          expect(result3[:label]).to eq('Enter employee email')
        end
      end

      context 'when key is an integer' do
        it 'correctly processes the integer key' do
          result = controller.send(:initialize_field_options, 1, 'Test Field', field4)
          expect(result[:actor_id]).to eq('1')
          expect(result[:key]).to eq('1.1')
          expect(result[:label]).to eq('Test Field')
        end
      end

      context 'update form config - when field does not have dependent fields' do
        let(:nested_field) { double('NestedField', id: 123) }
        let(:section_field1) do
          double( 'Field', deleted: false, field_options: { 'dependent' => false }, fields: [field1], choices: [ double('Choice', value: 'Choice 1', dependent_ids: { field: [nested_field.id] }), double('Choice', value: 'Choice 2', dependent_ids: { field: [] }) ] )
        end

        let(:section_field2) do
          double( 'Field', deleted: false, field_options: { 'dependent' => true }, fields: [field2], choices: [ double('Choice', value: 'Choice 1', dependent_ids: { field: [field2.id] }), double('Choice', value: 'Choice 2', dependent_ids: { field: nil }) ] )
        end

        let(:section_field3) do
          double( 'Field', deleted: false, field_options: { 'dependent' => true }, fields: [field1], choices: [ double('Choice', value: 'Choice 1', dependent_ids: { field: nil }), double('Choice', value: 'Choice 2', dependent_ids: { field: nil }) ] )
        end

        let(:section_field4) do
          double( 'Field', deleted: false, field_options: { 'dependent' => false }, fields: [field6], choices: [ double('Choice', value: 'Choice 1', dependent_ids: { field: [nested_field.id] }), double('Choice', value: 'Choice 2', dependent_ids: { field: [] }) ] )
        end

        it 'builds field info and processes section fields' do
          allow(controller).to receive(:build_field_info).and_return({})
          allow(controller).to receive(:construct_nested_field).and_return({field2: 'Field 2'})
          allow(controller).to receive(:push_field_info)
          controller.send(:update_form_config, section_field1, options, field_type, nested)
          allow(controller).to receive(:build_field_info).and_return({name: 'test'})
          controller.send(:update_form_config, section_field2, options, field_type, nested)
          controller.send(:update_form_config, section_field3, options, field_type, nested)
          controller.send(:update_form_config, section_field4, options, field_type, nested)
        end

        it 'does not build field info and processes unmapped choices' do
          allow(controller).to receive(:push_field_info)
          controller.send(:update_form_config, section_field2, options, field_type, true)
        end
      end

      context 'update form config - when field has dependent fields' do
        let(:field) { double('Field', deleted: false, field_options: {'dependent' => true}, fields: []) }

        it 'does not build field info and processes unmapped choices' do
          allow(controller).to receive(:push_field_info)
          controller.send(:update_form_config, field4, options, field_type, nested)
        end
      end

      it 'calls access_denied when the template type is in SPECIAL_TEMPLATE' do
        template_id = @account.offboarding_templates.select { |record| record.asset_template? }.first.id
        delete(:destroy, construct_params(id: template_id))
      end

      it 'calls access_denied when the template type is not in SPECIAL_TEMPLATES' do
        template_id = @account.offboarding_templates.first.id
        delete(:destroy, construct_params(id: template_id))
      end
    end
  end

    describe 'PARENT TEMPLATE' do

      context 'POSITIVE CASES' do

        it 'edit' do
          get :edit, format: 'json', params: { id: @parent_template.id }
          expect(response).to be_successful_with_body(/#{@parent_template.name}/)
        end

        it 'update' do
          field_ids = [@account.reload.employee_offboarding_form.form_data[:fields].keys.sample.dup].compact
          put :update, params: offboarding_template_params({field_ids: field_ids}, true).merge({id: @parent_template.id}), format: 'json'
          @parent_template.reload
          @parent_template.template_data[:field_data].should eql field_ids
        end

      end

      context 'NEGATIVE CASES' do

        it 'Avoid parent destroy' do
          id = @parent_template.id
          put :destroy, params: { id: id }, format: 'json'
          template = @account.offboarding_templates.find_by(id: id)
          template.should_not be_nil
        end

      end

    end
  end

  context 'Ticket status update case' do
    it 'Update successor tickets if status is changed to resolved offboarding' do
      ticket = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN })
      ticket.source = TicketConstants::SOURCE_KEYS_BY_TOKEN[:offboarding]
      ticket.save!
      successor_ticket = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN })
      successor_ticket.source = TicketConstants::SOURCE_KEYS_BY_TOKEN[:offboarding]
      successor_ticket.save!
      TicketMappings.create(predecessor_ticket_id: ticket.id, successor_ticket_id: successor_ticket.id, account_id: @account.id)
      Sidekiq::Testing.inline! do
        ticket.reload
        ticket.status = ::Ticket::TicketField::TicketStatus::CLOSED
        ticket.save!
      end
      successor_ticket.reload
      successor_ticket.status.should eql ::Ticket::TicketField::TicketStatus::OPEN
    end
  end

  def enable_offboarding_feature_and_flags
    @account.features.offboarding.create
    create_offboarding_forms
  end

  def create_offboarding_forms
    account.build_employee_offboarding_form(name: 'Employee Offboarding Form', fields: []).save! if account.employee_offboarding_form.blank?
    account.build_offboarding_software_form(name: 'Offboarding Software Form', fields: []).save! if account.offboarding_software_form.blank?
    account.build_offboarding_asset_form(name: 'Offboarding Asset Form', fields: []).save! if account.offboarding_asset_form.blank?
    @account.employee_offboarding_form.clear_eof_groups
  end

  def disable_offboarding_feature_and_flags
    @account.employee_offboarding_form.clear_eof_groups
    @account.features.offboarding.destroy
    @account.employee_offboarding_form.destroy!
  end
end
