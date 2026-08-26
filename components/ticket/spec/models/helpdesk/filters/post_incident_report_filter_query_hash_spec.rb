# frozen_string_literal: true
RSpec.describe Helpdesk::Filters::PostIncidentReportFilterQueryHash do
  let(:query) { [{ 'condition' => 'state', 'operator' => 'is_in', 'value' => ['1'], 'type' => 'default' }] }
  subject { described_class.new(query) }

  describe '#transform' do
    it 'calls super and modifies the query hash as expected' do
      allow(subject).to receive(:system_format?).and_return(true)
      expect(subject.send(:transform)).to eq([{'condition' => 'state', 'ff_name' => 'default', 'operator' => 'is_in', 'type' => 'default', 'value' => '1'}])
    end
  end

  describe '#transform_query' do
    let(:query) { { 'condition' => 'state', 'operator' => 'is_in', 'ff_name' => 'State', 'value' => ['1'], 'type' => 'default', 'datasource' => 1 } }
    it 'slices necessary keys and transforms the query correctly' do
      allow(subject).to receive(:system_format?).and_return(true)
      expect(subject.send(:transform_query, query)).to include('condition', 'operator', 'ff_name', 'value', 'type', 'datasource')
    end
  end

  describe '#transform_condition' do
    let(:query) { [{ 'condition' => 'state', 'operator' => 'is_in', 'ff_name' => 'State', 'value' => ['1'], 'type' => 'default', 'datasource' => 1 }] }
    it 'calls condition_to_system_format when system format is required' do
      allow(subject).to receive(:system_format?).and_return(true)
      expect(subject).to receive(:condition_to_system_format).with(query)
      subject.send(:transform_condition, query)
    end

    it 'returns nil if not system format' do
      allow(subject).to receive(:system_format?).and_return(false)
      expect(subject).not_to receive(:condition_to_system_format).with(query)
      subject.send(:transform_condition, query)
    end
  end

  describe '#condition_to_system_format' do
    let(:query) { { 'condition' => 'state' } }
    it 'returns correct hash with default values and sanitized condition' do
      expect(subject.send(:condition_to_system_format, query)).to eq({'ff_name' => 'default', 'condition' => 'state', 'type' => 'default'})
    end
  end

  describe '#sanitize_condition_param' do
    it 'returns correct mapping or original condition' do
      expect(subject.send(:sanitize_condition_param, 'impacted_services')).to eq('cmdb_requests.item_id')
      expect(subject.send(:sanitize_condition_param, 'state')).to eq('state')
    end
  end

  describe '#transform_value' do
    it 'transforms value based on field type and system format' do
      query = { 'condition' => 'created_at', 'operator' => 'is_greater_than', 'value' => '2023-01-01', 'type' => 'default' }
      allow(subject).to receive(:system_format?).and_return(true)
      expect(subject.send(:transform_value, query)).to include('2023-01-01')
    end

    it 'transforms value returns nil if not system format' do
      query = { 'condition' => 'state', 'operator' => 'is_in', 'value' => ['1'], 'type' => 'default' }
      expect(subject.send(:transform_value, query)).to be_nil
    end
  end

  describe '#date_time_field?' do
    let(:query) { { 'condition' => 'created_at', 'operator' => 'is_greater_than', 'value' => '2023-01-01', 'type' => 'default' } }
    it 'identifies date-time fields correctly' do
      expect(subject.send(:date_time_field?, query)).to be_truthy
    end
  end

  describe '#transform_datetime_field' do
    it 'formats date ranges when value is hash' do
      query = { 'value' => { 'from' => '2023-01-01', 'to' => '2023-01-02' } }
      allow(subject).to receive(:system_format?).and_return(true)
      expect(subject.send(:transform_datetime_field, query)).to include('01 Jan 2023 - 02 Jan 2023')
    end

    it 'formats date ranges when value is string' do
      query = { 'value' => '2023-01-01' }
      allow(subject).to receive(:system_format?).and_return(true)
      expect(subject.send(:transform_datetime_field, query)).to eq('2023-01-01')
    end

    it 'returns nil if not system format' do
      query = { 'value' => { 'from' => '2023-01-01', 'to' => '2023-01-02' } }
      expect(subject.send(:transform_datetime_field, query)).to be_nil
    end
  end

  describe '#date_range_format' do
    let(:query) { { 'value' => { 'from' => '2023-01-01', 'to' => '2023-01-02' } } }
    it 'formats the date range as expected' do
      allow(subject).to receive(:system_format?).and_return(true)
      expect(subject.send(:date_range_format, query)).to eq('01 Jan 2023 - 02 Jan 2023')
    end
  end

  describe '#format_time' do
    it 'formats time correctly' do
      allow(subject).to receive(:system_format?).and_return(true)
      allow(Time.zone).to receive(:parse).with('2023-01-01').and_return(Time.zone.local(2023, 1, 1))
      expect(subject.send(:format_time, '2023-01-01')).to eq('01 Jan 2023')
    end

    it 'returns nil if not system format' do
      allow(subject).to receive(:system_format?).and_return(false)
      allow(Time.zone).to receive(:parse).with('2023-01-01').and_return(Time.zone.local(2023, 1, 1))
      expect(subject.send(:format_time, '2023-01-01')).to be_nil
    end
  end

  describe '#transform_value_to_system' do
    it 'transforms array type values' do
      query = { 'value' => %w(1 2 3), 'condition' => 'state' }
      expect(subject.send(:transform_value_to_system, query)).to eq('1,2,3')
    end

    it 'transforms string type values' do
      query = { 'value' => '1,2,3', 'condition' => 'state' }
      expect(subject.send(:transform_value_to_system, query)).to eq('1,2,3')
    end

    it 'transforms values if it is a autocomplete field' do
      query = { 'value' => [{ 'id' => 1, 'name' => Faker::Name.name }, { 'id' => 2, 'name' => Faker::Name.name }], 'condition' => 'impacted_services' }
      expect(subject.send(:transform_value_to_system, query)).to eq('1,2')
    end
  end

  describe '#autocomplete_field?' do
    let(:query) { { 'condition' => 'impacted_services' } }
    it 'correctly identifies autocomplete fields' do
      expect(subject.send(:autocomplete_field?, query)).to be_truthy
    end
  end
end
