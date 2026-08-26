# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Solution::KnowledgeCue::Details do
  describe '#call' do
    context 'when params has assigned set to true' do
      it 'calls version handler with path assigned_cue_details' do
        version_handler_double = instance_double(Solution::KnowledgeCue::VersionHandler)
        allow(Solution::KnowledgeCue::VersionHandler).to receive(:new).and_return(version_handler_double)
        expect(version_handler_double).to receive(:call)

        described_class.new(params: { id: 1, assigned: 'true' }).call

        expect(Solution::KnowledgeCue::VersionHandler).to have_received(:new).with(params: {
          method: :GET,
          path: :assigned_cue_details,
          cue_id: 1
        })
      end
    end

    context 'when params has assigned set to false' do
      it 'calls version handler with path suggested_cue_details' do
        version_handler_double = instance_double(Solution::KnowledgeCue::VersionHandler)
        allow(Solution::KnowledgeCue::VersionHandler).to receive(:new).and_return(version_handler_double)
        expect(version_handler_double).to receive(:call)

        described_class.new(params: { id: 1, assigned: 'false' }).call

        expect(Solution::KnowledgeCue::VersionHandler).to have_received(:new).with(params: {
          method: :GET,
          path: :suggested_cue_details,
          cue_id: 1
        })
      end
    end
  end
end
