# frozen_string_literal: true

RSpec.shared_examples 'cache behavior' do
  describe 'from_request_store' do
    before { RequestStore.clear! }

    it 'memoizes result in RequestStore.store[:itam_ci_list]' do
      reader = instance_double(described_class.reader_class)
      allow(described_class.reader_class).to receive(:new).and_return(reader)
      expect(reader).to receive(:list).once.and_return(itam_api_response)
      actual_response = described_class.fetch_data(query_params)
      expect(actual_response).to eq(itam_api_response)
      # RequestStore.store[:itam_ci_list] will be empty for Itam::Cache::ImpactedService
      expect(RequestStore.store[:itam_ci_list]).to eq(itam_api_response) if described_class.name == 'Itam::Cache::ConfigItem'
    end
  end

  describe 'clear_fetched_data' do
    before { RequestStore.clear! }

    it 'clears RequestStore.store[:itam_ci_list]' do
      RequestStore.store[:itam_ci_list] = {assets: [{ 'asset_id': 1, 'name': 'A' }]}
      described_class.clear_fetched_data('itam_ci_list')
      expect(RequestStore.store[:itam_ci_list]).to be_nil
    end
  end

  describe 'collect_data_from_response' do
    it 'collects item fields from response' do
      actual_result = described_class.collect_data_from_response(itam_api_response, fields).with_indifferent_access
      expect(actual_result).to eq(expected_result)
    end

    it 'should not collects item fields from response when the response is blank' do
      actual_result = described_class.collect_data_from_response({}, fields)
      expect(actual_result).to be_blank
    end
  end
end
