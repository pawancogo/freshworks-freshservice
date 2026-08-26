# frozen_string_literal: true
require_relative '../../spec_helper'

describe Asset::ConfigItemsImportWorker, type: :worker do
  include Cmdb::CmdbTestHelper

  let(:account) { @account }
  let(:ci_type) { create_ci_type }
  let(:user) { add_test_agent(account) }
  let(:file_path) { '/tmp/test_import.csv' }
  let(:params) { { ci_type_id: ci_type.id, user_id: user.id, items: { fields: {}, ci_type_fields: {} }, file_path: file_path } }
  let(:worker) { described_class.new(params) }
  let(:mock_item) { double('ConfigItem') }

  before do
    hardware_ci_type = double('HardwareCiType', id: 1)
    ci_types_double = double('CiTypes', find_from_cache: ci_type, hardware: hardware_ci_type)
    allow(Account).to receive(:current).and_return(account)
    allow(account).to receive(:ci_types).and_return(ci_types_double)
    allow(account).to receive(:all_users).and_return(double(find: user))
    allow(account).to receive(:config_items_import).and_return(double(destroy: true))
    allow(ci_type).to receive(:root_id).and_return(1)
    allow(user).to receive(:make_current)
    allow(worker).to receive(:fetch_import_object).and_return(double(load_attributes: mock_item))
    allow(worker).to receive(:read_file)
    allow(worker).to receive(:disable_user_activation)
    allow(worker).to receive(:enable_user_activation)
    allow(worker).to receive(:get_integ_redis_key).and_return(false)
    allow(worker).to receive(:set_integ_redis_key)
    allow(worker).to receive(:increment_redis_key)
    allow(worker).to receive(:set_others_hash_key)
    allow(worker).to receive(:set_others_redis_rpush)
    allow(worker).to receive(:get_others_hash_keys).and_return({})
    allow(worker).to receive(:remove_integ_redis_key)
    allow(worker).to receive(:get_error_message).and_return(%w[error message])
    allow(User).to receive(:reset_current_user)
    allow(Admin::DataImportMailer).to receive_message_chain(:items_import_status_email, :deliver_custom)
    worker.instance_variable_set(:@rows, [['header'], ['row1']])
    worker.instance_variable_set(:@account, account)
    worker.instance_variable_set(:@ci_type, ci_type)
    worker.instance_variable_set(:@import_user, user)
  end

  describe '#import' do
    before do
      import_object = double('ImportObject', load_attributes: mock_item)
      worker.instance_variable_set(:@import_object, import_object)
      allow(mock_item).to receive(:ci_type_id).and_return(99999)
      allow(ci_type).to receive(:id).and_return(1)
    end

    it 'calls is_assets_enabled? when ci_type_id mismatch (line 39)' do
      expect(Asset::CiTypeToAssetType).to receive(:is_assets_enabled?).and_return(true)
      expect(worker).to receive(:increment_redis_key).with(anything, :failed)
      worker.send(:import, {}, {}, file_path)
    end

    it 'calls is_assets_enabled? when ci_type_id mismatch - assets disabled (line 39)' do
      expect(Asset::CiTypeToAssetType).to receive(:is_assets_enabled?).and_return(false)
      expect(worker).to receive(:increment_redis_key).with(anything, :failed)
      worker.send(:import, {}, {}, file_path)
    end
  end
end
