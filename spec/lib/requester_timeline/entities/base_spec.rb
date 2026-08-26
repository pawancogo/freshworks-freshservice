# frozen_string_literal: true

require 'spec_helper'

RSpec.describe RequesterTimeline::Entities::Base, type: :unit do
  subject(:entity_handler) { described_class.new }

  describe '#display_event_type' do
    it 'raises NotImplementedError' do
      expect { entity_handler.display_event_type }.to raise_error(NotImplementedError)
    end
  end

  describe '#batch_fetch' do
    it 'raises NotImplementedError' do
      expect { entity_handler.batch_fetch([]) }.to raise_error(NotImplementedError)
    end
  end

  describe '#accessible?' do
    it 'raises NotImplementedError' do
      expect { entity_handler.accessible?(nil, nil) }.to raise_error(NotImplementedError)
    end
  end

  describe '#build_event_data' do
    it 'raises NotImplementedError' do
      expect { entity_handler.build_event_data({}, nil, nil) }.to raise_error(NotImplementedError)
    end
  end

  describe '#build_deleted_event_data' do
    it 'raises NotImplementedError' do
      expect { entity_handler.build_deleted_event_data({}) }.to raise_error(NotImplementedError)
    end
  end
end
