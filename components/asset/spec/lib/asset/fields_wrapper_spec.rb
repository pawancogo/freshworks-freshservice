# frozen_string_literal: true
RSpec.describe Asset::FieldsWrapper do
  include Cmdb::CmdbTestHelper
  include WorkspaceHelper

  before do
    @primary_ws = Workspace.primary_workspace
  end

  context '#asset_overview_fields' do
    it 'should return default root fields for the asset overview page' do
      fields_result = Asset::FieldsWrapper.new.asset_overview_fields
      expect(fields_result.class).to be(Array)
      expect(fields_result.select { |field| field['field_name'].eql?('ci_type_id') }).not_to be_nil
      # expect(asset_type_field['field_value']).to eql(asset.ci_type_name)
    end

    it 'should return the last updated - source field' do
      field_names = Asset::FieldsWrapper.new.asset_overview_fields.map { |field| field['field_name'] }
      expect(field_names).to include('last_updated_source')
    end

    it 'should return the created by - user field' do
      field_names = Asset::FieldsWrapper.new.asset_overview_fields.map { |field| field['field_label'] }
      expect(field_names).to include('Last updated by - User')
    end

    it 'should return sources field' do
      field_names = Asset::FieldsWrapper.new.asset_overview_fields.map { |field| field['field_name'] }
      expect(field_names).to include('sources')
    end
  end

  context '#export_root_field_headers' do

    it 'should return default export fields along with last updated source fields for export page' do
      fields_result = Asset::FieldsWrapper.new.export_root_field_headers
      expect(fields_result.map { |field| field[:label] }).to include('Last updated by - Source')
    end

    it 'should return default export fields along with workspace field for export page when multi_workspace_mode is enabled' do
      allow_any_instance_of(Account).to receive(:multi_workspace_mode?).and_return(true)
      fields_result = Asset::FieldsWrapper.new.export_root_field_headers
      expect(fields_result.map { |field| field[:label] }).to include('Workspace')
    end

    it 'should return default export fields without workspace field for export page when multi_workspace_mode is disabled' do
      allow_any_instance_of(Account).to receive(:multi_workspace_mode?).and_return(false)
      fields_result = Asset::FieldsWrapper.new.export_root_field_headers
      expect(fields_result.map { |field| field[:label] }).not_to include('Workspace')
    end

    it 'should correctly translate field in export fields' do
      current_locale = I18n.locale
      I18n.locale = :ca
      fields_result = Asset::FieldsWrapper.new.export_root_field_headers
      asset_type_field = fields_result.find { |field| field[:value] == 'ci_type_name' }
      expect(asset_type_field[:label]).to be_eql("Tipus d'actiu")
    ensure
      I18n.locale = current_locale
    end

    it 'should return selected as true when default_export_selected is true' do
      fields_result = Asset::FieldsWrapper.new.export_root_field_headers
      asset_type_field = fields_result.find { |field| field[:value] == 'created_by_source' }
      expect(asset_type_field[:selected]).to be_eql(true)
    end

    context 'Sources field' do

      it 'should return default export fields along with sources field for export page' do
        fields_result = Asset::FieldsWrapper.new.export_root_field_headers
        expect(fields_result.map { |field| field[:label] }).to include('Sources')
      end

      it 'should return selected as true when default_export_selected is true' do
        fields_result = Asset::FieldsWrapper.new.export_root_field_headers
        asset_type_field = fields_result.find { |field| field['field_name'] == 'sources' }
        expect(asset_type_field[:selected]).to be_eql(true)
      end
    end
  end

  context 'Asset inventory page data table' do

    it 'should return default data table fields with last updated source fields' do
      fields_result = Asset::FieldsWrapper.new.asset_data_table_fields
      expect(fields_result.map { |field| field[:name] }).to include('last_updated_source')
    end

    it 'should return default export fields along with workspace field when multi_workspace_mode is enabled' do
      allow_any_instance_of(Account).to receive(:multi_workspace_mode?).and_return(true)
      fields_result = Asset::FieldsWrapper.new.asset_data_table_fields
      expect(fields_result.map { |field| field[:name] }).to include('workspace')
    end

    it 'should return default export fields without workspace field when multi_workspace_mode is disabled' do
      allow_any_instance_of(Account).to receive(:multi_workspace_mode?).and_return(false)
      fields_result = Asset::FieldsWrapper.new.asset_data_table_fields
      expect(fields_result.map { |field| field[:name] }).not_to include('workspace')
    end
  end

  context 'Asset inventory page filter' do
    it 'should return filter fields with translation for msp fields when msp mode is enabled' do
      allow_any_instance_of(Account).to receive(:msp_enabled?).and_return(true)
      fields_result = Asset::FieldsWrapper.new.asset_filter_fields
      expect(fields_result[:department_id][:name]).to eq(I18n.t('user.department_msp'))
    end

    it 'should return filter fields with translation for msp fields when msp mode is disabled' do
      allow_any_instance_of(Account).to receive(:msp_enabled?).and_return(false)
      fields_result = Asset::FieldsWrapper.new.asset_filter_fields
      expect(fields_result[:department_id][:name]).to eq(I18n.t('user.department'))
    end

    it 'should return filter fields with past date values for created and updated date fields' do
      fields_result = Asset::FieldsWrapper.new.asset_filter_fields
      expect(fields_result[:created_at][:options]).to eq(Cmdb::CmdbHelper::CREATED_WITHIN_VALUES.map { |opt| [opt[2], I18n.t(opt[1]) ] })
      expect(fields_result[:created_at][:options]).to eq(Cmdb::CmdbHelper::CREATED_WITHIN_VALUES.map { |opt| [opt[2], I18n.t(opt[1]) ] })
    end

    it 'should return filter fields with future date values for end of life date fields' do
      fields_result = Asset::FieldsWrapper.new.asset_filter_fields
      expect(fields_result[:end_of_life][:options]).to eq(Cmdb::CmdbHelper::EXPIRY_RANGE_VALUES.map { |opt| [opt[2], I18n.t(opt[1]) ] })
    end
  end

  context 'Asset Workflow event fields' do

    context 'workspace cases' do
      before(:each) do
        allow_any_instance_of(Account).to receive(:multi_workspace_mode?).and_return(true)
        allow(Workspace).to(receive(:multi_workspace_mode?).and_return(true))
        allow_any_instance_of(Account).to receive(:global_workspace?).and_return(true)
      end

      it 'should return default workflow event fields along with workspace field when multi_workspace_mode is enabled' do
        fields_result = Asset::FieldsWrapper.new.workflow_fields('event')
        expect(fields_result[:workspace_id]).not_to be_nil
      end

      it 'should return default workflow event fields without workspace field when multi_workspace_mode is disabled' do
        allow_any_instance_of(Account).to receive(:multi_workspace_mode?).and_return(false)
        allow_any_instance_of(Account).to receive(:global_workspace?).and_return(false)
        fields_result = Asset::FieldsWrapper.new.workflow_fields('event')
        expect(fields_result[:workspace_id]).to be_nil
      end

      it 'should not return workspace field with choies when current workspace is not global workspace' do
        allow_any_instance_of(Account).to receive(:global_workspace?).and_return(false)
        allow_any_instance_of(User).to receive(:privileged_workspace_from_cache).and_return({view_ci: [@primary_ws.display_id]})
        fields_result = Asset::FieldsWrapper.new.workflow_fields('event')
        expect(fields_result[:workspace_id][3].size).to eq(0)
      end
    end
  end

  context 'Asset Workflow filter fields' do

    it 'should return default workflow filter fields along with sources field' do
      fields_result = Asset::FieldsWrapper.new.workflow_fields('filter')
      expect(fields_result.find { |field| field[:name] == :sources }).not_to be_nil
    end

    it 'should return department choices when department_search is not enabled' do
      allow_any_instance_of(Account).to receive(:department_search_enabled?).and_return(false)
      fields_result = Asset::FieldsWrapper.new.workflow_fields('filter')
      department_field = fields_result.find { |field| field[:name] == :department_id }
      expect(department_field[:choices]).not_to be_empty
      expect(department_field[:data_url]).to be_nil
    end

    it 'should return department choices url when department_search is enabled' do
      allow_any_instance_of(Account).to receive(:department_search_enabled?).and_return(true)
      fields_result = Asset::FieldsWrapper.new.workflow_fields('filter')
      department_field = fields_result.find { |field| field[:name] == :department_id }
      expect(department_field[:choices]).to be_empty
      expect(department_field[:data_url]).to eq('/search/autocomplete/departments')
    end
  end

  context 'Asset Workflow action fields' do

    it 'should return department choices when department_search is not enabled' do
      allow_any_instance_of(Account).to receive(:department_search_enabled?).and_return(false)
      fields_result = Asset::FieldsWrapper.new.workflow_fields('action')
      department_field = fields_result.find { |field| field[:name] == :department_id }
      expect(department_field[:choices]).not_to be_empty
      expect(department_field[:data_url]).to be_nil
    end

    it 'should return department choices url when department_search is enabled' do
      allow_any_instance_of(Account).to receive(:department_search_enabled?).and_return(true)
      fields_result = Asset::FieldsWrapper.new.workflow_fields('action')
      department_field = fields_result.find { |field| field[:name] == :department_id }
      expect(department_field[:choices]).to be_empty
      expect(department_field[:data_url]).to eq('/search/autocomplete/departments')
    end
  end

  context 'Asset Workflow placeholder fields' do
    it 'should return placeholder fields with display_id' do
      fields_result = Asset::FieldsWrapper.new.workflow_fields('placeholder')
      display_id_field = fields_result.find { |field| field.include?('asset_display_id') }
      expect(display_id_field).not_to be_nil
    end
  end
end
