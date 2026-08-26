# frozen_string_literal: true

require 'spec_helper'

# spec/helpers/tpcr_helper_methods_spec.rb
require 'rails_helper'

RSpec.describe TpcrHelperMethods, type: :helper do
  describe '#activities_response' do
    let(:item) { double('Item', class: double(name: 'Ticket'), display_id: 123, created_at: Time.zone.now) }
    let(:account) { double('Account', id: 1) }
    let(:request) { double('Request', protocol: 'https://', host_with_port: 'test.host') }

    before do
      helper.instance_variable_set(:@item, item)
      allow(Account).to receive(:current).and_return(account)
      allow(helper).to receive(:request).and_return(request)
      allow(helper).to receive(:cname).and_return('ticket')
      allow(helper).to receive(:private_api?).and_return(false)
      allow(helper).to receive(:sanitize_data).and_return('cleaned')
    end

    context 'when user exists in database' do
      it 'sets is_agent to true when user is an agent' do
        agent_user = double('User', agent?: true)
        allow(User).to receive(:find_by).with(id: 123).and_return(agent_user)

        activities = [
          {
            content: 'Agent replied',
            actor: { id: 123, name: 'Agent Smith', original_id: nil, original_name: nil },
            sub_contents: nil,
            created_at: Time.zone.now
          }
        ]
        helper.instance_variable_set(:@activities, activities)

        result = helper.activities_response

        expect(result[:activities].first[:actor][:is_agent]).to be true
      end

      it 'sets is_agent to false  and removed from hash when user is not an agent' do
        regular_user = double('User', agent?: false)
        allow(User).to receive(:find_by).with(id: 456).and_return(regular_user)

        activities = [
          {
            content: 'Customer replied',
            actor: { id: 456, name: 'John Customer', original_id: nil, original_name: nil },
            sub_contents: nil,
            created_at: Time.zone.now
          }
        ]
        helper.instance_variable_set(:@activities, activities)

        result = helper.activities_response

        expect(result[:activities].first[:actor][:is_agent]).to be nil
      end
    end

    context 'when user does not exist in database' do
      it 'excludes is_agent key when user is not found' do
        allow(User).to receive(:find_by).with(id: 999).and_return(nil)

        activities = [
          {
            content: 'Unknown user activity',
            actor: { id: 999, name: 'Unknown User', original_id: nil, original_name: nil },
            sub_contents: nil,
            created_at: Time.zone.now
          }
        ]
        helper.instance_variable_set(:@activities, activities)

        result = helper.activities_response

        expect(result[:activities].first[:actor]).not_to have_key(:is_agent)
      end
    end
  end
end
