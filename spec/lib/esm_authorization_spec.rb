# frozen_string_literal: true

require 'spec_helper'

RSpec.describe EsmAuthorization do

  let(:mock_executor_instance) { Object.new.extend(EsmAuthorization) }

  context 'test Esm Authorization' do

    class Request
      def get?
        true
      end
    end

    it 'should test permissible method in esm authorization' do
      allow(mock_executor_instance).to receive(:request).and_return(Request.new)
      allow(mock_executor_instance).to receive(:action).and_return(:edit)

      result = mock_executor_instance.safe_send(:permissible, 1, [1, 2])
      expect(result).to eq(true)

      result = mock_executor_instance.safe_send(:permissible, 1, [2])
      expect(result).to eq(true)

      result = mock_executor_instance.safe_send(:permissible, 2, [1, 2])
      expect(result).to eq(true)

      result = mock_executor_instance.safe_send(:permissible, 3, [1, 2])
      expect(result).to eq(nil)

      allow(mock_executor_instance).to receive(:action).and_return(:update)
      result = mock_executor_instance.safe_send(:permissible, 1, [1, 2])
      expect(result).to eq(true)

      result = mock_executor_instance.safe_send(:permissible, 3, [1, 2])
      expect(result).to eq(nil)
    end

    it 'returns true if permissible returns true when workspace is nil' do
      allow(mock_executor_instance).to receive(:request).and_return(double(get?: false))
      allow(mock_executor_instance).to receive(:action).and_return(:update)
      allow(Workspace).to receive(:current).and_return(nil)
      user_double = double
      allow(user_double).to receive(:user_workspaces).with(anything).and_return([double(display_id: 42)])
      allow(user_double).to receive(:customer?).and_return(false)
      allow(mock_executor_instance).to receive(:current_user).and_return(user_double)
      allow(mock_executor_instance).to receive(:resource).and_return(:some_resource)
      stub_const('EsmAuthorization::ABILITIES', { some_resource: [double(action: :update, name: :test, account_level_access: false, business_agent: false)] })
      allow(mock_executor_instance).to receive(:fetch_privileges).and_return([double(action: :update, name: :test, account_level_access: false, business_agent: false)])
      allow(mock_executor_instance).to receive(:permissible).with(nil, [42]).and_return(true)

      result = mock_executor_instance.safe_send(:esm_allowed?)
      expect(result).to eq(true)
    end

    it 'returns true if permissible returns true when workspace is present' do
      allow(mock_executor_instance).to receive(:request).and_return(double(get?: false))
      allow(mock_executor_instance).to receive(:action).and_return(:update)
      workspace = double(display_id: 42, restricted: false)
      allow(Workspace).to receive(:current).and_return(workspace)
      user_double = double
      allow(user_double).to receive(:user_workspaces).with(anything).and_return([double(display_id: 42)])
      allow(user_double).to receive(:customer?).and_return(false)
      allow(mock_executor_instance).to receive(:current_user).and_return(user_double)
      allow(mock_executor_instance).to receive(:resource).and_return(:some_resource)
      stub_const('EsmAuthorization::ABILITIES', { some_resource: [double(action: :update, name: :test, account_level_access: false, business_agent: false)] })
      allow(mock_executor_instance).to receive(:fetch_privileges).and_return([double(action: :update, name: :test, account_level_access: false, business_agent: false)])
      allow(mock_executor_instance).to receive(:permissible).with(42, [42]).and_return(true)

      result = mock_executor_instance.safe_send(:esm_allowed?)
      expect(result).to eq(true)
    end

    it 'returns false if permissible returns false when workspace is present' do
      allow(mock_executor_instance).to receive(:request).and_return(double(get?: false))
      allow(mock_executor_instance).to receive(:action).and_return(:update)
      workspace = double(display_id: 42, restricted: false)
      allow(Workspace).to receive(:current).and_return(workspace)
      user_double = double
      allow(user_double).to receive(:user_workspaces).with(anything).and_return([double(display_id: 42)])
      allow(user_double).to receive(:customer?).and_return(false)
      allow(mock_executor_instance).to receive(:current_user).and_return(user_double)
      allow(mock_executor_instance).to receive(:resource).and_return(:some_resource)
      stub_const('EsmAuthorization::ABILITIES', { some_resource: [double(action: :update, name: :test, account_level_access: false, business_agent: false)] })
      allow(mock_executor_instance).to receive(:fetch_privileges).and_return([double(action: :update, name: :test, account_level_access: false, business_agent: false)])
      allow(mock_executor_instance).to receive(:permissible).with(42, [42]).and_return(false)

      result = mock_executor_instance.safe_send(:esm_allowed?)
      expect(result).to eq(false)
    end
  end
end
