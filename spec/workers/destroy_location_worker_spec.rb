# frozen_string_literal: true
require 'rails_helper'
require 'sidekiq/testing'

RSpec.describe DestroyLocationWorker, type: :worker do
  include Cmdb::CmdbTestHelper

  let(:location) { create_location }
  let!(:sub_locations) { Array.new(6) { create_location(parent_id: location.id) } }

  before do
    allow(Rails.logger).to receive(:warn)
    allow(Rails.logger).to receive(:error)
  end

  describe '#perform' do
    context 'when location is not found' do
      it 'logs a warning' do
        DestroyLocationWorker.new.perform(location_id: -1)
        expect(Rails.logger).to have_received(:warn).with('Location with ID -1 not found')
      end
    end

    context 'when location is found' do
      it 'destroys sub-locations in batches and deletes the parent location' do
        DestroyLocationWorker.new.perform(location_id: location.id)
        sub_locations.each do |sub_location|
          expect(Cmdb::Location.find_by(id: sub_location.id)).to be_nil
        end
        expect(Cmdb::Location.find_by(id: location.id)).to be_nil
      end

      it 'logs an error if an exception occurs' do
        allow(Cmdb::Location).to receive(:find_by).and_raise(StandardError.new('Test error'))
        DestroyLocationWorker.new.perform(location_id: location.id)
        expect(Rails.logger).to have_received(:error).with('Error in DestroyLocationWorker: Test error')
      end
    end
  end
end
