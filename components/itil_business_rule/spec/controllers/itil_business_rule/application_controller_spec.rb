# frozen_string_literal: true
require 'spec_helper'

RSpec.describe ItilBusinessRule::ApplicationController, type: :controller, v2_controller: true do

  routes { ItilBusinessRule::Engine.routes }

  describe '#engine_url_for' do
    it 'calls itil_business_rule_engine.url_for with only_path: false' do
      expect(controller).to receive_message_chain(:itil_business_rule_engine, :url_for).with(only_path: false)
      controller.send(:engine_url_for)
    end
  end

  describe '#blueprint_options' do
    it 'returns view and root keys when meta_info is nil' do
      opts = controller.send(:blueprint_options, view_name: :index, root_name: :business_rule)
      expect(opts).to eq({ view: :index, root: :business_rule })
    end

    it 'merges meta_info when present' do
      meta = { count: 2, page: 1 }
      # provide present? for plain hash in spec env if ActiveSupport is absent
      def meta.present?; !empty?; end unless meta.respond_to?(:present?)
      opts = controller.send(:blueprint_options, view_name: :show, root_name: :business_rule, meta_info: meta)
      expect(opts).to eq({ view: :show, root: :business_rule, count: 2, page: 1 })
    end
  end
end
