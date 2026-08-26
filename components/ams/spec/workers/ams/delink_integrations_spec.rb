# frozen_string_literal: true
require_relative '../../spec_helper'

describe Ams::DelinkIntegrations do
  include Cmdb::CmdbTestHelper
  it { is_expected.to be_processed_in :destroy_cmdb_config_items }
  it { is_expected.to be_retryable 3 }

  let(:asset) { create_config_item(ci_type_id: @account.ci_types.services.id) }

  describe 'enqueue' do
    it 'should enqueue worker and increase job size' do
      expect { described_class.enqueue({}) }.to change(described_class.jobs, :size).by(1)
    end
  end

  describe '#calling delink worker' do
    it 'should call delink service' do
      expect_any_instance_of(Ams::IntegrationsDelinkService).to receive(:initialize).once.and_return('')
      expect_any_instance_of(Ams::IntegrationsDelinkService).to receive(:delink_integrations).once.and_return('')
      described_class.new.perform({ asset_id: asset.display_id })
    end
  end

end
