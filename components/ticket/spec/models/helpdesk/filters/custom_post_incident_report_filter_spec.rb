# frozen_string_literal: true
describe Helpdesk::Filters::CustomPostIncidentReportFilter do
  let(:filter) { described_class.new }

  describe '#workspace_condition' do
    subject { described_class.workspace_condition }

    it 'returns the workspace condition hash' do
      expect(subject).to eq({
        'condition' => 'workspace_id',
        'operator' => 'is_in',
        'value' => [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s],
        'ff_name' => 'default',
        'type' => 'default'
      })
    end
  end

  describe '#created_at_condition' do
    subject { described_class.created_at_condition('six_months') }

    it 'returns the created_at condition hash' do
      expect(subject).to eq({
        'condition' => 'created_at',
        'operator' => 'is_greater_than',
        'value' => 'six_months',
        'ff_name' => 'default',
        'type' => 'default'
      })
    end
  end

  describe '#get_query_hash' do
    context 'when multi_workspace_mode is true' do
      before { allow(Workspace).to receive(:multi_workspace_mode?).and_return(true) }

      it 'returns the PIR_DEFAULT_FILTERS_ESM for the given filter name' do
        expect(described_class.get_query_hash('all_reports')).to include(described_class.workspace_condition)
      end
    end

    context 'when multi_workspace_mode is false' do
      before { allow(Workspace).to receive(:multi_workspace_mode?).and_return(false) }

      it 'returns the PIR_DEFAULT_FILTERS for the given filter name' do
        expect(described_class.get_query_hash('all_reports')).not_to include(described_class.workspace_condition)
      end
    end
  end

  describe '#default_views' do
    it 'returns an array of default views with id, name, and default' do
      expect(described_class.default_views).to all(include(:id, :name, :default))
    end
  end

  describe '#deserialize_from_params' do
    let(:params) { { wf_model: 'ModelName', wf_id: '1', filter_name: 'test_filter' } }
    subject { filter.deserialize_from_params(params) }

    it 'assigns filter parameters correctly' do
      expect(subject.model_class_name).to eq('ModelName')
      expect(subject.id).to eq(1)
      expect(subject.name).to eq('test_filter')
    end
  end

  describe '#results' do

    before do
      allow(filter).to receive(:model_class).and_return(Helpdesk::PostIncidentReport)
      allow(filter).to receive(:sql_conditions).and_return(['conditions'])
      allow(filter).to receive(:impacted_services_join).and_return(['joins'])
      allow(Helpdesk::PostIncidentReport).to receive(:select).and_return(Helpdesk::PostIncidentReport)
      allow(Helpdesk::PostIncidentReport).to receive(:where).and_return(Helpdesk::PostIncidentReport)
      allow(Helpdesk::PostIncidentReport).to receive(:joins).and_return(Helpdesk::PostIncidentReport)
      allow(Helpdesk::PostIncidentReport).to receive(:preload).and_return(Helpdesk::PostIncidentReport)
      allow(Helpdesk::PostIncidentReport).to receive(:order).and_return(['result'])
      filter.instance_variable_set(:@personalised_columns, [])
    end

    it 'returns the expected records' do
      expect(filter.results).to eq(['result'])
    end
  end

  describe '#impacted_services_join' do
    subject { filter.impacted_services_join }

    it 'returns the correct join conditions' do
      expect(subject).to eq([ticket: :cmdb_impacted_services])
    end
  end

  describe '#deserialize_from_params' do
    let(:params) { { wf_model: 'ModelName', wf_id: '1', filter_name: 'test_filter', data_hash: nil, filter: 'all_reports' } }
    subject { filter.deserialize_from_params(params) }

    it 'initializes and assigns filter parameters correctly' do
      expect(subject.model_class_name).to eq('ModelName')
      expect(subject.id).to eq(1)
      expect(subject.name).to eq('test_filter')
      expect(subject.query_hash).not_to be_empty
    end
  end

  describe '#sql_conditions' do
    let(:params) { {} }

    before do
      allow(filter).to receive(:conditions).and_return([])
    end

    it 'builds and returns SQL conditions' do
      expect(filter.sql_conditions(params)).to be_a(Array)
    end
  end

  describe '#append_condition_values' do
    it 'appends condition values correctly' do
      all_sql_conditions = ['condition1']
      sql_condition = %w('condition2 value1 value2)
      filter.append_condition_values(all_sql_conditions, sql_condition)
      expect(all_sql_conditions).to eq(%w(condition1 value1 value2))
    end
  end

  describe '#default_filter_hash' do
    context 'when filter name is provided' do
      it 'returns the correct default filter for a given filter name' do
        allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
        expect(filter.default_filter_hash('all_reports')).not_to be_empty
      end
    end

    context 'when filter name is not provided' do
      it 'returns the all_reports filter' do
        allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
        expect(filter.default_filter_hash(nil)).not_to be_empty
      end
    end
  end

  describe '#get_op_list' do
    it 'returns the first operator of the specified container class' do
      expect(filter.get_op_list('dropdown')).to eq(:is_in)
      expect(filter.get_op_list('created_at')).to eq(:is_greater_than)
    end
  end

  describe '#default_order' do
    it 'returns created_at as the default order' do
      expect(filter.default_order).to eq('created_at')
    end
  end

  describe '#sort_order_query' do
    it 'returns the correct sort order query' do
      filter.instance_variable_set(:@order, 'created_at')
      filter.instance_variable_set(:@order_type, 'DESC')
      expect(filter.sort_order_query).to eq('post_incident_reports.created_at DESC')
    end
  end
end
