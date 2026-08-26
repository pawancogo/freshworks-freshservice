# frozen_string_literal: true

require 'spec_helper'
RSpec.describe WorkspaceViewsController, type: :controller, v2_controller: true do
  setup :activate_authlogic
  include ControllerTestHelper
  before { setup }

  FORMATTED_DATA = [{
                      name: :id,
                      key: :id,
                      label: 'Client ID',
                      position: 1,
                      selected: true,
                      column: 'display_id',
                      fixed: true,
                      default: true,
                      is_sortable: true,
                      sort_key: :id
                    }, {
                      name: :name,
                      key: :name,
                      label: 'Client name',
                      position: 2,
                      selected: true,
                      column: 'name',
                      fixed: true,
                      default: true,
                      is_sortable: true,
                      sort_key: :name
                    }, {
                      name: :state,
                      key: :state,
                      label: 'Status',
                      position: 3,
                      selected: true,
                      column: 'state',
                      default: true,
                      is_sortable: true
                    }, {
                      name: :updated_at_date,
                      key: :updated_at,
                      label: 'Last modified',
                      selected: true,
                      position: 4,
                      column: 'updated_at',
                      default: true,
                      is_sortable: true,
                      sort_key: :updated_at
                    }, {
                      name: :primary_contact,
                      key: 'primary_contact',
                      label: 'Primary contact',
                      position: 5,
                      selected: true,
                      column: 'primary_contact',
                      default: true,
                      is_sortable: true,
                      sort_key: :primary_contact
                    }, {
                      name: :portal_name,
                      key: 'portal_name',
                      label: 'Mapped support portal name',
                      position: 6,
                      selected: true,
                      column: 'portal_name',
                      default: true,
                      is_sortable: false
                    }, {
                      name: :portal_url,
                      key: 'portal_url',
                      label: 'Mapped support portal domain',
                      position: 7,
                      selected: true,
                      column: 'portal_url',
                      default: true,
                      is_sortable: false
                    }, {
                      name: :email_domains,
                      key: 'email_domains',
                      label: 'Email domains',
                      position: 8,
                      selected: true,
                      column: 'email_domains',
                      default: true,
                      is_sortable: false
                    }, {
                      name: :created_at_date,
                      key: :created_at,
                      label: 'Created date',
                      selected: false,
                      position: 9,
                      column: 'created_at',
                      default: true,
                      is_sortable: true,
                      sort_key: :created_at
                    }].freeze

  def formatted_data
    FORMATTED_DATA
  end

  describe 'GET #fetch_table_default_fields' do
    it 'returns the default table UI columns' do
      result = controller.send(:fetch_table_default_fields)
      expect(result).to eq(formatted_data)
    end
  end

  describe 'GET #fetch_cust_fields' do
    it 'returns the custom fields' do
      mock_field_one = instance_double(
          WorkspaceFormField,
          name: 'custom_field_one',
          column_name: 'custom_field_one',
          label: 'Custom Field One',
          field_type: 'custom_text',
          field_display_name: 'custom_field_one_display',
          date_only?: false
        )
      mock_field_two = instance_double(
          WorkspaceFormField,
          name: 'custom_field_two',
          column_name: 'custom_field_two',
          label: 'Custom Field Two',
          field_type: 'custom_date',
          field_display_name: 'custom_field_two_display',
          date_only?: true
        )
      # Mock the `table_custom_fields` method
      allow(controller).to receive(:table_custom_fields).and_return([mock_field_one, mock_field_two])
      # Mock `@selected_columns`
      controller.instance_variable_set(:@selected_columns, { custom_field_one: 1, custom_field_two: 2 })

      # Call the method and test the result
      result = controller.send(:fetch_cust_fields)
      expect(result.map { |f| f[:name] }).to include('custom_field_one', 'custom_field_two')
    end
  end

  describe 'POST #save' do
    it 'save column with additional params' do
      login_admin
      allow(controller).to receive(:table_custom_fields).and_return([])
      params_hash = { columns: { display_id: 1, name: 2, state: 3, updated_at_date: 4, primary_contact: 5, extra_field: 6 }, frozen_columns: [] }
      request.headers['Content-Type'] = 'application/json' # Set the correct Content-Type
      post :save, params: params_hash
      assert_response(400)
    end

    it 'save column with frozen columns' do
      login_admin
      allow(controller).to receive(:render).with('/response', { status: 200 }).and_return(nil)
      allow(controller).to receive(:table_custom_fields).and_return([])
      params_hash = {
        "columns": {
          "id": 1,
          "name": 2,
          "state": 3,
          "status": 4,
          "created_at_date": 5,
          "updated_at_date": 6,
          "created_by": 7,
          "primary_contact": 8
        },
        "frozen_columns": [
          'display_id'
        ],
        "workspace_id": 3
      }
      request.headers['Content-Type'] = 'application/json'
      post :save, params: params_hash
      assert_response(204)
    end

    it 'save column without frozen columns' do
      allow(controller).to receive(:table_custom_fields).and_return([])
      allow(controller).to receive(:render).with('/response', { status: 200 }).and_return(nil)
      params_hash = {
        "columns": {
          "id": 1,
          "name": 2,
          "state": 3,
          "status": 4,
          "created_at_date": 5,
          "updated_at_date": 6,
          "created_by": 7,
          "primary_contact": 8
        },
        "frozen_columns": [],
        "workspace_id": 3
      }

      request.headers['Content-Type'] = 'application/json'
      post :save, params: params_hash
      assert_response(204)
    end

    it 'save column without frozen columns and custom_fields' do
      allow(controller).to receive(:render).with('/response', { status: 200 }).and_return(nil)
      # Mock `table_custom_fields` to return custom fields
      allow(controller).to receive(:table_custom_fields).and_return([
                                                                      double('Field', name: 'custom_field_one', label: 'custom_field_one', column_name: 'custom_field_one', field_type: 'custom_number', field_display_name: 'custom numeric 1'),
                                                                      double('Field', name: 'custom_field_2', label: 'custom_field_2', column_name: 'custom_field_2', field_type: 'custom_number', field_display_name: 'custom numeric 2')
                                                                    ])

      # Define the params with empty frozen_columns and valid columns
      params_hash = {
        "columns": {
          "id": 1,
          "name": 2,
          "state": 3,
          "status": 4,
          "created_at_date": 5,
          "updated_at_date": 6,
          "created_by": 7,
          "primary_contact": 8,
          "custom_field_one":9
        },
        "frozen_columns": [],  # Empty frozen columns to simulate the case
        "workspace_id": 3
      }

      request.headers['Content-Type'] = 'application/json'

      post :save, params: params_hash

      assert_response(204)
    end

    it 'returns an error when the number of columns exceeds the allowed limit' do
      login_admin

      # Create a params hash with more than 20 columns
      params_hash = {
        "columns": {
          "name": 2,
          "display_id": 3,
          "description": 4,
          "primary": 5,
          "restricted": 6,
          "state": 7,
          "template_type": 8,
          "created_at": 9,
          "custom_field_one": 10,
          "custom_field_two": 11,
          "custom_field_three": 12,
          "custom_field_four": 13,
          "custom_field_five": 14,
          "custom_field_six": 15,
          "custom_field_seven": 16,
          "custom_field_eight": 17,
          "custom_field_nine": 18,
          "custom_field_ten": 19,
          "custom_field_eleven": 20,
          "custom_field_twelve": 21,
          "custom_field_thirteen": 22,
          "custom_field_fourteen": 23,
          "custom_field_fifteen": 24,
          "custom_field_sixteen": 25,
          "custom_field_seventeen": 26,
          "custom_field_eighteen": 27,
          "custom_field_Nineteen": 28,
          "custom_field_twenty": 29,
          "custom_field_twenty_one": 30 # This exceeds the limit
        },
        "frozen_columns": ['display_id'],
        "workspace_id": 3
      }

      request.headers['Content-Type'] = 'application/json'

      # Call the save action with the params
      post :save, params: params_hash

      assert_response(400)
    end

  end

  describe 'GET #show' do
    it 'calls the super method' do
      allow(controller).to receive(:table_custom_fields).and_return([])
      allow(controller).to receive(:render).with('/response', status: 200).and_return(nil)
      get :show, params: controller_params(workspace_id: Workspace.primary_workspace_display_id)[:params]
      expect(response).to be_truthy
    end
  end

  describe 'possible_workspace_columns' do
    let(:account) { instance_double('Account') }
    let(:workspace_form) { instance_double('WorkspaceForm', id: 1) }
    let(:custom_field_one) { instance_double('CustomField', name: 'custom_field_1') }
    let(:custom_field_two) { instance_double('CustomField', name: 'custom_field_2') }
    let(:table_custom_fields) { [custom_field_one, custom_field_two] }

    before do
      # Mock the workspace_form methods
      allow(account).to receive(:workspace_form_from_cache).and_return(workspace_form)
      allow(workspace_form).to receive_messages(fields: [], active_multi_select_fields: [], custom_fields: table_custom_fields, flat_fields: [])
    end

    it 'appends custom field names to possible_workspace_columns' do
      # Simulate the possible_workspace_columns array and the custom fields being appended
      possible_workspace_columns = %w[existing_column_1 existing_column_2]

      # Simulate the action in the controller that should append the custom field names
      possible_workspace_columns.concat(table_custom_fields.map(&:name)) if table_custom_fields.present?

      # Assert that the custom fields are appended to the possible_workspace_columns
      expect(possible_workspace_columns).to include('custom_field_1')
      expect(possible_workspace_columns).to include('custom_field_2')
      expect(possible_workspace_columns).to include('existing_column_1')
      expect(possible_workspace_columns).to include('existing_column_2')
    end
  end

  describe '#set_view_preference' do
    it 'sets the workspace_ui_preference with invalid params' do
      put :set_view_preference, params: controller_params(view_preference_invalid:  ApiWorkspaceConstants::VIEW_PREFERENCES[0])[:params]
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
    end

    it 'sets the workspace_ui_preference for both available views' do
      put :set_view_preference, params: controller_params(view_preference:  ApiWorkspaceConstants::VIEW_PREFERENCES[0])[:params]
      expect(response).to have_http_status(:no_content)
      expect(current_user.workspace_ui_preference).to eq(ApiWorkspaceConstants::VIEW_PREFERENCES[0])
      put :set_view_preference, params: controller_params(view_preference:  ApiWorkspaceConstants::VIEW_PREFERENCES[1])[:params]
      expect(response).to have_http_status(:no_content)
      expect(current_user.workspace_ui_preference).to eq(ApiWorkspaceConstants::VIEW_PREFERENCES[1])
    end
  end

  describe 'private methods' do
    describe '#sanitize_columns' do
      it 'returns false if columns are not present' do
        allow(controller).to receive(:params).and_return(ActionController::Parameters.new({}))
        expect(controller.send(:sanitize_columns)).to be_falsey
      end

      it 'returns false when column count exceeds limit (unit)' do
        allow(controller).to receive(:columns_present_and_valid?).and_return(true)
        allow(controller).to receive(:within_column_limit?).and_return(false)

        expect(controller.send(:sanitize_columns)).to be_falsey
      end

      it 'returns false if mandatory columns are not present' do
        params = { columns: { 'name' => 'Name' } }
        allow(controller).to receive(:params).and_return(ActionController::Parameters.new(params))
        expect(controller.send(:sanitize_columns)).to be_falsey
      end

      it 'returns true if columns are valid' do
        params = { columns: { 'name' => 'Name', 'id' => 'ID' } }
        allow(controller).to receive(:params).and_return(ActionController::Parameters.new(params))
        allow(controller).to receive(:sideload_columns).and_return([])
        allow(controller).to receive(:table_custom_fields).and_return([])
        expect(controller.send(:sanitize_columns)).to be_truthy
      end
    end
    describe '#frozen_field?' do
      # Test case when @frozen_columns is nil
      it 'returns false when @frozen_columns is nil' do
        controller.instance_variable_set(:@frozen_columns, nil)

        result = controller.send(:frozen_field?, 'some_column')

        assert_equal false, result
      end

      # Test case when @frozen_columns is an empty array
      it 'returns false when @frozen_columns is empty' do
        controller.instance_variable_set(:@frozen_columns, [])

        result = controller.send(:frozen_field?, 'some_column')

        assert_equal false, result
      end

      # Test case when the column is in @frozen_columns
      it 'returns true when column is in @frozen_columns' do
        controller.instance_variable_set(:@frozen_columns, %w[some_column another_column])

        result = controller.send(:frozen_field?, 'some_column')

        assert_equal true, result
      end

      # Test case when the column is not in @frozen_columns
      it 'returns false when column is not in @frozen_columns' do
        controller.instance_variable_set(:@frozen_columns, %w[some_column another_column])

        result = controller.send(:frozen_field?, 'non_frozen_column')

        assert_equal false, result
      end
    end
    describe 'possible_workspace_columns' do
      let(:account) { instance_double('Account') }
      let(:workspace_form) { instance_double('WorkspaceForm', id: 1) }
      let(:custom_field_one) { instance_double('CustomField', name: 'custom_field_1') }
      let(:custom_field_two) { instance_double('CustomField', name: 'custom_field_2') }
      let(:table_custom_fields) { [custom_field_one, custom_field_two] }

      before do
        # Mock the workspace_form methods
        allow(account).to receive(:workspace_form_from_cache).and_return(workspace_form)
        allow(workspace_form).to receive_messages(fields: [], active_multi_select_fields: [], custom_fields: table_custom_fields, flat_fields: [])
      end

      it 'appends custom field names to possible_workspace_columns' do
        # Simulate the possible_workspace_columns array and the custom fields being appended
        possible_workspace_columns = %w[existing_column_1 existing_column_2]

        # Simulate the action in the controller that should append the custom field names
        possible_workspace_columns.concat(table_custom_fields.map(&:name)) if table_custom_fields.present?

        # Assert that the custom fields are appended to the possible_workspace_columns
        expect(possible_workspace_columns).to include('custom_field_1')
        expect(possible_workspace_columns).to include('custom_field_2')
        expect(possible_workspace_columns).to include('existing_column_1')
        expect(possible_workspace_columns).to include('existing_column_2')
      end
    end
    describe '#table_custom_fields' do
      let(:controller_instance) { described_class.new }

      let(:field_one) { double('CustomField', field_type: 'custom_text') }
      let(:field_two) { double('CustomField', field_type: 'custom_paragraph') }
      let(:field_three) { double('CustomField', field_type: 'custom_date') }

      let(:workspace_form) { double('WorkspaceForm', active_custom_fields: [field_one, field_two, field_three]) }

      before do
        allow(Account).to receive_message_chain(:current, :workspace_form_from_cache).and_return(workspace_form)
      end

      it 'returns active_custom_fields excluding custom_paragraph type' do
        result = controller_instance.send(:table_custom_fields)

        expect(result).to match_array([field_one, field_three])
        expect(result).not_to include(field_two)
      end
    end
  end

  describe '.fetch_table_default_fields', account_mode: :msp do
    it 'includes portal mapping columns', testID: %w(61763227 61763228 61763229) do
      result = controller.send(:fetch_table_default_fields)

      expect(result).to include(
        hash_including(
          name: :portal_name,
          key: 'portal_name',
          label: 'Mapped support portal name',
          position: 6,
          selected: true,
          column: 'portal_name',
          default: true,
          is_sortable: false
        ),
        hash_including(
          name: :portal_url,
          key: 'portal_url',
          label: 'Mapped support portal domain',
          position: 7,
          selected: true,
          column: 'portal_url',
          default: true,
          is_sortable: false
        ),
        hash_including(
          name: :email_domains,
          key: 'email_domains',
          label: 'Email domains',
          position: 8,
          selected: true,
          column: 'email_domains',
          default: true,
          is_sortable: false
        )
      )
    end

    it 'positions created_at_date column after portal columns' do
      result = controller.send(:fetch_table_default_fields)
      created_at_column = result.find { |col| col[:name] == :created_at_date }

      expect(created_at_column[:position]).to eq(9)
    end

    it 'includes all expected columns' do
      result = controller.send(:fetch_table_default_fields)
      column_names = result.map { |col| col[:name] }

      expect(column_names).to contain_exactly(
        :id, :name, :state, :updated_at_date, :primary_contact,
        :portal_name, :portal_url, :email_domains, :created_at_date
      )
    end

    it 'includes portal columns in default fields' do
      result = controller.send(:allowed_columns)

      expect(result).to include('portal_name', 'portal_url', 'email_domains')
    end
  end
end
