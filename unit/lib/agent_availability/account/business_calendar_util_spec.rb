# frozen_string_literal: true
require "#{ROOT}/lib/agent_availability/account/business_calendar_util"
RSpec.describe AgentAvailability::Account::BusinessCalendarUtil, type: :unit do
  describe '#group_by_account_id' do
    context 'when the input is valid' do
      let(:account_calendar_ids) { ["123:101:1", "124:102:2", "123:103:1"] }

      it 'groups business calendar IDs by account ID' do
        result = described_class.group_by_account_id(account_calendar_ids)
        expected_result = {
          123 => [101, 103],
          124 => [102]
        }
        expect(result).to eq(expected_result)
      end
    end

    context 'when the input is empty' do
      let(:account_calendar_ids) { [] }

      it 'returns an empty hash' do
        result = described_class.group_by_account_id(account_calendar_ids)
        expect(result).to eq({})
      end
    end
  end
end
