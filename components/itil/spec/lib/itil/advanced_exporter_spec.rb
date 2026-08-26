# frozen_string_literal: true
require_relative '../../spec_helper'
require(Rails.root.join('components/itil/spec/helpers/itil/pcr_advanced_export_helper.rb'))

RSpec.describe Itil::AdvancedExporter do
  include ::Itil::PcrAdvancedExportHelper

  describe 'Advanced Export' do
    it('should perform export') do
      @agent.make_current
      export_params = advanced_export_payload('change')
      described_class.new(export_params).export
    end

    it('should perform advanced export when filters_v2 is enabled') do
      @agent.make_current
      stub_search_response('change')
      export_params = advanced_export_payload('change')
      described_class.new(export_params).export
    end
  end
end
