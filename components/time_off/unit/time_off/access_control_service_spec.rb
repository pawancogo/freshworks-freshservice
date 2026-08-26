# frozen_string_literal: true
require_relative '../../../../components/time_off/app/services/time_off/access_control_service'

RSpec.describe TimeOff::AccessControlService, type: :unit do
  let(:current_user) { double('User', id: 1) }
  let(:params) { {} }

  describe '#initialize' do
    it 'initializes with current_user and params' do
      service = described_class.new(current_user, params)
      expect(service.instance_variable_get(:@current_user)).to eq(current_user)
      expect(service.instance_variable_get(:@params)).to eq(params)
    end
  end

  describe '#allowed_to_access?' do
    let(:service) { described_class.new(current_user, params) }

    context 'when user is a helpdesk agent' do
      before do
        allow(current_user).to receive(:helpdesk_agent?).and_return(true)
      end

      context 'when requesting for self' do
        it 'returns true' do
          expect(service.allowed_to_access?).to be true
        end
      end

      context 'when requesting for someone else' do
        let(:params) { { user_id: '2' } }

        context 'when user has request_for_absence_for_someone_else privilege' do
          before do
            allow(current_user).to receive(:privilege?).with(:request_for_absence_for_someone_else).and_return(true)
          end

          it 'returns true' do
            expect(service.allowed_to_access?).to be true
          end
        end

        context 'when user does not have request_for_absence_for_someone_else privilege' do
          before do
            allow(current_user).to receive(:privilege?).with(:request_for_absence_for_someone_else).and_return(false)
          end

          it 'returns false' do
            expect(service.allowed_to_access?).to be false
          end
        end

        context 'when no user_id is provided' do
          let(:params) { {} }

          it 'returns true' do
            expect(service.send(:allowed_to_access?)).to be true
          end
        end
      end
    end
  end
end
