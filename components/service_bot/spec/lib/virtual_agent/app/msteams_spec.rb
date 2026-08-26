# frozen_string_literal: true

require 'spec_helper'
RSpec.describe VirtualAgent::App::Msteams do
  def msteams_app_double
    double('Msteams', configs: {
      inputs: {
        channel_id: 7839866231326601953,
        ml_suggestions: true
      }
    }.with_indifferent_access
    )
  end

  describe '#configs' do
    it 'returns installed app configs' do
      expected = { inputs: { channel_id: 7839866231326601953, ml_suggestions: true } }.with_indifferent_access
      expect(VirtualAgent::App::Msteams.new(installed_app: msteams_app_double).configs).to eq(expected)
    end
  end
end
