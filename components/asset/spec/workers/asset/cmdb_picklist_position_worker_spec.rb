# frozen_string_literal: true
require_relative '../../spec_helper'

module Asset
  class CmdbPicklistPositionWorkerSpec
    RSpec.describe Asset::PicklistPositionWorker, type: :worker do
      include(Asset::AssetsTestHelper)

      let(:worker) { described_class.new }
      let(:dd_field) { Cmdb::CiTypeField.find_by(name: "state_#{Cmdb::CiType.consumable.id}") }
      let(:picklist_values) { dd_field.picklist_values }
      let(:args) { { dd_field_name: "state_#{Cmdb::CiType.consumable.id}" } }
      let(:picklist_redis_key) { Itil::RedisKeys::CMDB_PICKLIST_POSITION_LOCK % { account_id: Account.current.id, dd_field_id: dd_field.id } }

      before do
        allow(BaseRedis).to receive(:key_exists?).and_return(false)
        allow(BaseRedis).to receive(:remove_key)
      end

      describe '#perform' do
        context 'when there are picklist values without positions' do
          it 'assigns positions to all pending picklist values' do
            picklist_values.last.update!(position: nil)
            allow(dd_field).to receive(:picklist_values).and_return(picklist_values)
            worker.perform(args)
            picklist_values.reload
            expect(picklist_values.last.position).to eq(3)
          end
        end

        context 'when picklist values already have positions' do
          it 'does not reassign positions' do
            assigned_positions = []
            picklist_values.each do |value|
              current_position = rand(1..10)
              value.update(position: current_position)
              assigned_positions << current_position
            end
            worker.perform(args)
            picklist_values.reload
            actual_positions = picklist_values.pluck(:position)
            expect(actual_positions).to be_eql(assigned_positions.sort)
          end
        end

        context 'when the Redis key exists' do
          it 'removes the Redis key after performing the task' do
            allow(BaseRedis).to receive(:key_exists?).with(picklist_redis_key).and_return(true)
            worker.perform(args)
            expect(BaseRedis).to have_received(:remove_key).once
          end
        end

        context 'when an error occurs' do
          it 'logs the error' do
            allow(worker).to receive(:assign_position).and_raise(StandardError, 'Something went wrong')
            expect(Rails.logger).to receive(:error).with(/exception_message=Something went wrong/)
            worker.perform(args)
          end

          it 'logs the error and remove the redis key for releasing the distributed lock to enqueue the worker' do
            allow(worker).to receive(:assign_position).and_raise(StandardError, 'Something went wrong')
            allow(BaseRedis).to receive(:key_exists?).with(picklist_redis_key).and_return(true)
            expect(Rails.logger).to receive(:error).with(/exception_message=Something went wrong/)
            worker.perform(args)
            expect(BaseRedis).to have_received(:remove_key).once
          end
        end
      end

      describe '#assign_position' do
        it 'calculates the new position correctly' do
          picklist_values.each { |value| value.update(position: nil) }
          worker.perform(args)
          picklist_values.reload
          expect(picklist_values[0].position).to eq(1)
          expect(picklist_values[1].position).to eq(2)
          expect(picklist_values[2].position).to eq(3)
        end
      end
    end
  end
end
