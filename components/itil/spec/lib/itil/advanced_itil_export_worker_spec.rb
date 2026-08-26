# frozen_string_literal: true
require_relative '../../spec_helper'
require(Rails.root.join('components/itil/spec/helpers/itil/pcr_advanced_export_helper.rb'))

RSpec.describe Itil::AdvancedItilExportWorker do
  include ::Itil::PcrAdvancedExportHelper

  describe 'PCR Advanced Export' do
    Itil::PcrAdvancedExportHelper::ADVANCED_FILTER_SUPPORTED_MODULES.each do |module_name|
      after(:all) do
        @export_params = nil
      end

      before(:each) do
        @agent.make_current
        @export_params = advanced_export_payload(module_name)
      end

      it 'should perform' do
        stub_search_response(module_name)
        described_class.new(@export_params).perform
      end

      it "should perform with #{module_name.pluralize} count 1000" do
        stub_search_response(module_name, count: 1000)
        described_class.new(@export_params).perform
      end

      it "should perform with more than 10000 #{module_name.pluralize}" do
        stub_search_response(module_name, count: 10100)
        described_class.new(@export_params).perform
      end

      it "should perform with more than 20000 #{module_name.pluralize}" do
        stub_search_response(module_name, count: 20110)
        described_class.new(@export_params).perform
      end

      it "should perform with more than 20000 #{module_name.pluralize}" do
        stub_search_response(module_name, count: 20110)
        @export_params[:state_filter] = Itil::PcrAdvancedExportHelper::MODULE_STATE_FILTERS[module_name]
        described_class.new(@export_params).perform
      end

      it "should perform #{module_name.pluralize} export with default csv if invalid format is provided" do
        stub_search_response(module_name, count: 20110)
        @export_params[:format] = 'csv_1'
        described_class.new(@export_params).perform
      end

      it "should remove old data export if agent has reached #{module_name.pluralize} export limit" do
        stub_search_response(module_name, count: 20110)
        data_export1 = create_data_export(module_name)
        data_export2 = create_data_export(module_name)
        data_export3 = create_data_export(module_name)
        described_class.new(@export_params).perform
      ensure
        data_export1&.destroy
        data_export2&.destroy
        data_export3&.destroy
      end

      it "should enqueue 2 batches when count is exactly 20000 #{module_name.pluralize}" do
        stub_search_response(module_name, count: 20000)
        described_class.new(@export_params).perform
      end

      it "should send no #{module_name} email when count is zero" do
        stub_search_response(module_name, count: 0)
        described_class.new(@export_params).perform
      end

      it "should send no #{module_name} email when count is zero and global ws_id passed" do
        stub_search_response(module_name, count: 0)
        described_class.new(@export_params.merge(workspace_id: 1)).perform
      end

      it "should send failure email when #{module_name} export fails" do
        # query item failing
        stub_search_response(module_name, count: 0)
        allow_any_instance_of(described_class).to receive(:item_data).and_raise(RestClient::Exception)
        described_class.new(@export_params).perform

        # setup export failing
        stub_search_response(module_name, count: 0)
        allow_any_instance_of(described_class).to receive(:setup_data_for_export).and_raise(RestClient::Exception)
        described_class.new(@export_params).perform
      end
    end
  end

  describe 'Change Advanced Filters Export' do
    before do
      @agent.make_current
    end

    it 'should perform' do
      stub_search_response('change')
      adv_hash = { all: [{ 'condition' => 'created_at', 'operator' => 'is_greater_than', 'type' => 'default', 'value' => 'six_months' }]}
      export_params = export_payload.merge(export_type: 'change', advanced_data_hash: adv_hash)
      described_class.new(export_params).perform
    end

    it "should perform with more than 10000" do
      stub_search_response('change', count: 10100)
      adv_hash = { all: [{ 'condition' => 'created_at', 'operator' => 'is_greater_than', 'type' => 'default', 'value' => 'six_months' }]}
      export_params = export_payload.merge(export_type: 'change', advanced_data_hash: adv_hash)
      described_class.new(export_params).perform
    end

    it "should perform with more than 20000" do
      stub_search_response('change', count: 20110)
      adv_hash = { any: [{ 'condition' => 'created_at', 'operator' => 'is_greater_than', 'type' => 'default', 'value' => 'six_months' }]}
      export_params = export_payload.merge(export_type: 'change', advanced_data_hash: adv_hash)
      described_class.new(export_params).perform
    end

    it "should perform with more than 20000 with state filter closed_at" do
      stub_search_response('change', count: 20110)
      adv_hash = { all: [{ 'condition' => 'created_at', 'operator' => 'is_greater_than', 'type' => 'default', 'value' => 'six_months' }]}
      export_params = export_payload.merge(export_type: 'change', advanced_data_hash: adv_hash, state_filter: 'closed_at')
      described_class.new(export_params).perform
    end

    it "should sort by display_id" do
      stub_search_response('change', count: 10100)
      class_obj = described_class.new(advanced_export_payload('change'))
      assert_equal class_obj.send(:export_sort_by), 'display_id'
      class_obj.send(:add_state_filter_conditions, 'created_at')
      assert_equal class_obj.export_params[:wf_order], 'display_id'
    end

    it "should add batch condition of display_id" do
      stub_search_response('change', count: 10100)
      class_obj = described_class.new(advanced_export_payload('change'))
      class_obj.send(:setup_data_for_export)
      class_obj.send(:add_batch_conditions, 2)
      assert_equal class_obj.export_params[:data_hash].first['condition'], 'display_id'
    end
  end
end
