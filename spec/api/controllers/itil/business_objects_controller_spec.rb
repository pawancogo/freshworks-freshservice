# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Itil::BusinessObjectsController, type: :controller, v2_controller: true do
  include ControllerTestHelper
  include WorkspaceHelper
  include WorkspacesHelper
  include Itil::BoLegoHelper

  def wrap_cname(params)
    { business_object: params }
  end
  before { setup }

  context '#BusinessObjectsController' do

    before_all do
      @primary_workspace = Account.current.workspaces.find_by(primary: true)
      @new_workspace = create_workspace({})
    end

    it 'should fetch items in primary_workspace when workspace_id is given' do
      stub_public_api
      create_business_object(workspace_id: @primary_workspace.display_id)
      get :index, params: controller_params(workspace_id: @primary_workspace.display_id)[:params]
      res = JSON.parse(response.body)
      assert_equal res.dig('meta', 'count'), @primary_workspace.business_objects.count
    end

    it 'should fetch items in new workspace' do
      stub_public_api
      create_business_object(workspace_id: @new_workspace.display_id)
      get :index, params: controller_params(workspace_id: @new_workspace.display_id)[:params]
      res = JSON.parse(response.body)
      assert_equal res.dig('meta', 'count'), @new_workspace.business_objects.count
    end

    it 'should show an item in ESM account' do
      stub_public_api

      dummy_bo = create_business_object(workspace_id: @primary_workspace.display_id)
      local_ent_data = dummy_lego_entity_data
      local_ent_data['fields'] = []
      local_ent_data['fields'].push(dummy_entity_field_data)
      local_entity = Lego::LegoEntity.new(local_ent_data)

      allow(Lego::LegoEntity).to receive(:find).and_return(local_entity)
      allow(Lego::LegoRecord).to receive(:count).and_return({count: 3})

      get :show, params: controller_params({ id: dummy_bo.id }, false)[:params]
      assert_response 200
      dummy_bo.delete
    end

    it 'should create lookup field with autocomplete type' do
      stub_private_api
      local_ent_data = dummy_lego_entity_data(
        form_options: {
          'fs_identity_fields' => Faker::Lorem.characters(number: 5),
          'unique_attributes' => 'name'
        }
      )
      local_ent_data['fields'] ||= []
      local_ent_data['fields'].push(dummy_entity_field_data)
      local_entity = Lego::LegoEntity.new(local_ent_data)
      dummy_bo = create_business_object(lego_entity_id: local_entity.id, title: local_entity.title)
      allow(Lego::LegoEntity).to receive(:find).and_return(local_entity)
      request_params = { title: dummy_bo.title, fields: local_ent_data['fields'], form_options: {} }
      put :update, params: construct_params(request_params.merge(id: dummy_bo.id), request_params)[:params]
      assert_response 200
      dummy_bo.delete
    end

    it 'should create lookup field with relationship type' do
      stub_private_api
      allow_any_instance_of(Account).to receive(:co_lookup_field_type?).and_return(true)
      local_ent_data = dummy_lego_entity_data
      local_entity = Lego::LegoEntity.new(local_ent_data)
      dummy_bo = create_business_object(lego_entity_id: local_entity.id)
      request_params = { title: dummy_bo.title, fields: entity_field_data, form_options: {} }
      allow(Lego::LegoEntity).to receive(:find).and_return(local_entity)
      put :update, params: construct_params(request_params.merge(id: dummy_bo.id), request_params)[:params]
      assert_response 200
      dummy_bo.delete
    end

    it 'should list all fields - non-business workspace' do
      get :list_fields, params: controller_params({workspace_id: @primary_workspace.display_id})[:params]
      assert_response 200
    end

    it 'should list all fields - business workspace' do
      get :list_fields, params: controller_params({workspace_id: @new_workspace.display_id})[:params]
      assert_response 200
    end

    it 'should set next page link header with correct path' do
      create_business_object(workspace_id: @primary_workspace.display_id, sneaky_save: true)
      create_business_object(workspace_id: @primary_workspace.display_id, sneaky_save: true)

      allow(Current).to receive(:private_api?).and_return(false)
      allow_any_instance_of(Itil::BusinessObjectsController).to receive(:per_page).and_return(1)

      request.env['PATH_INFO'] = objects_path
      get :index, params: controller_params[:params]

      link = response.headers['Link']
      expect(link).to be_present
      match = link.match(URI.regexp)
      expect(match).to be_present
      expect(Addressable::URI.parse(match[0]).path).to eq(objects_path)
    end

    it 'should get valid business objects' do
      stub_private_api
      create_business_object(workspace_id: @primary_workspace.display_id)
      bs2 = create_business_object(workspace_id: @primary_workspace.display_id)
      bs2.id_field = false
      bs2.save(validate: false)

      get :active, params: controller_params({workspace_id: @primary_workspace.display_id})[:params]
      expect(response.status).eql?(:ok)
      res = JSON.parse(response.body)
      expect(res['business_objects'].size).eql?(@primary_workspace.business_objects.count - 1)
    end
  end

  describe '#active' do
    before do
      allow_any_instance_of(Account).to receive(:old_sandbox?).and_return(true)
      business_objects = double('ActiveRecord::Relation')
      allow(Workspace).to receive_message_chain(:bound_identifier, :business_objects).and_return(business_objects)
      allow(business_objects).to receive(:where).with(id_field: true).and_return('filtered_objects')
      allow(@controller).to receive(:render_view)
    end

    it 'uses Workspace.bound_identifier.business_objects when old_sandbox? is true' do
      get :active, format: :json
      expect(Workspace).to have_received(:bound_identifier)
      expect(@controller).to have_received(:render_view).with(
        BusinessObjectBlueprint,
        'filtered_objects',
        200,
        hash_including(view: :summary, root: :business_objects)
      )
    end
  end

  describe '#handle_public_requests' do
    let(:controller) { described_class.new }

    before do
      # Setup basic controller state
      allow(controller).to receive(:action_name).and_return('show')
      allow(controller).to receive(:safe_send).and_return(nil)
    end

    context 'when Current.private_api? is true' do
      before do
        allow(Current).to receive(:private_api?).and_return(true)
        allow(controller).to receive(:channel_api?).and_return(false)
      end

      it 'does not call public method and continues normal flow' do
        expect(controller).not_to receive(:safe_send)

        # Should not return early, meaning normal flow continues
        result = controller.send(:handle_public_requests)
        expect(result).to be_nil
      end
    end

    context 'when channel_api? is true' do
      before do
        allow(Current).to receive(:private_api?).and_return(false)
        allow(controller).to receive(:channel_api?).and_return(true)
      end

      it 'does not call public method and continues normal flow' do
        expect(controller).not_to receive(:safe_send)

        # Should not return early, meaning normal flow continues
        result = controller.send(:handle_public_requests)
        expect(result).to be_nil
      end
    end

    context 'when both Current.private_api? and channel_api? are true' do
      before do
        allow(Current).to receive(:private_api?).and_return(true)
        allow(controller).to receive(:channel_api?).and_return(true)
      end

      it 'does not call public method and continues normal flow' do
        expect(controller).not_to receive(:safe_send)

        # Should not return early, meaning normal flow continues
        result = controller.send(:handle_public_requests)
        expect(result).to be_nil
      end
    end

    context 'when both Current.private_api? and channel_api? are false' do
      before do
        allow(Current).to receive(:private_api?).and_return(false)
        allow(controller).to receive(:channel_api?).and_return(false)
      end

      it 'constructs correct public method name for different actions' do
        # Test show action
        allow(controller).to receive(:action_name).and_return('show')
        expect(controller).to receive(:safe_send).with('public_show').and_return(true)
        controller.send(:handle_public_requests)

        # Test add_record action
        allow(controller).to receive(:action_name).and_return('add_record')
        expect(controller).to receive(:safe_send).with('public_add_record').and_return(true)
        controller.send(:handle_public_requests)

        # Test update_record action
        allow(controller).to receive(:action_name).and_return('update_record')
        expect(controller).to receive(:safe_send).with('public_update_record').and_return(true)
        controller.send(:handle_public_requests)

        # Test delete_records action
        allow(controller).to receive(:action_name).and_return('delete_records')
        expect(controller).to receive(:safe_send).with('public_delete_records').and_return(true)
        controller.send(:handle_public_requests)
      end

      it 'handles non-existent public methods gracefully with safe_send' do
        # Test an action that doesn't have a public equivalent
        allow(controller).to receive(:action_name).and_return('index')
        expect(controller).to receive(:safe_send).with('public_index').and_return(nil)

        # Should not raise an error due to safe_send, and should return nil (not early return)
        result = controller.send(:handle_public_requests)
        expect(result).to be_nil
      end
    end

    context 'edge cases' do
      before do
        allow(Current).to receive(:private_api?).and_return(false)
        allow(controller).to receive(:channel_api?).and_return(false)
      end

      it 'handles nil action_name gracefully' do
        allow(controller).to receive(:action_name).and_return(nil)
        expect(controller).to receive(:safe_send).with('public_').and_return(nil)

        expect do
          result = controller.send(:handle_public_requests)
          expect(result).to be_nil
        end.not_to raise_error
      end

      it 'handles empty action_name gracefully' do
        allow(controller).to receive(:action_name).and_return('')
        expect(controller).to receive(:safe_send).with('public_').and_return(nil)

        expect do
          result = controller.send(:handle_public_requests)
          expect(result).to be_nil
        end.not_to raise_error
      end
    end

    context 'testing the exact line 274 logic' do
      it 'correctly evaluates the unless condition with Current.private_api? true' do
        allow(Current).to receive(:private_api?).and_return(true)
        allow(controller).to receive(:channel_api?).and_return(false)

        # The condition "unless Current.private_api? || channel_api?" should be false (since Current.private_api? is true)
        # So safe_send should NOT be called
        expect(controller).not_to receive(:safe_send)
        controller.send(:handle_public_requests)
      end

      it 'correctly evaluates the unless condition with channel_api? true' do
        allow(Current).to receive(:private_api?).and_return(false)
        allow(controller).to receive(:channel_api?).and_return(true)

        # The condition "unless Current.private_api? || channel_api?" should be false (since channel_api? is true)
        # So safe_send should NOT be called
        expect(controller).not_to receive(:safe_send)
        controller.send(:handle_public_requests)
      end

      it 'correctly evaluates the unless condition with both false' do
        allow(Current).to receive(:private_api?).and_return(false)
        allow(controller).to receive(:channel_api?).and_return(false)
        allow(controller).to receive(:action_name).and_return('test_action')

        # The condition "unless Current.private_api? || channel_api?" should be true (since both are false)
        # So safe_send SHOULD be called
        expect(controller).to receive(:safe_send).with('public_test_action').and_return(true)
        controller.send(:handle_public_requests)
      end
    end
  end

  private

  def create_business_object(**overrides)
    Account.current.business_objects.new.tap do |business_object|
      business_object.lego_entity_id = overrides[:lego_entity_id] || Faker::Number.number(digits: 6)
      business_object.title = overrides[:title] || Faker::Lorem.characters(number: 10)
      business_object.id_field = true
      business_object.last_updated_user_id = Account.current.users.first.id
      business_object.workspace_id = overrides[:workspace_id] if overrides[:workspace_id]
      overrides[:sneaky_save] && business_object.save(validate: false)
      overrides[:sneaky_save] || business_object.save
      business_object
    end
  end

  def entity_field_data
    [{ label: 'New Lookup', type: 'RELATIONSHIP', position: 1, required: true, editable: true, visible: true, deleted: false,
      link: nil, placeholder: nil, hint: nil,
      related_entity_id: 1,
      field_options: {
        source_id: '-1',
        field_type: '1'
      },
      filterable: true,
      searchable: true,
      parent_id: nil,
    },
    { label: 'New Dropdwon', type: 'DROPDOWN', position: 2, required: true, editable: true, visible: true, deleted: false,
      link: nil, choices: [{ value: 'Low'}, { value: 'High'} ],
      placeholder: nil, hint: nil,
      field_options: {
        source_id: 0,
        field_id: Account.current.ticket_fields.where(name: 'priority').last.id,
        field_type: '2'
      },
      filterable: true, searchable: true, parent_id: nil,
    }
  ]
  end
end
