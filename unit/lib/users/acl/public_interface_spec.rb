# frozen_string_literal: true

require "#{ROOT}/lib/users/acl/public_interface"

RSpec.describe Users::Acl::PublicInterface, type: :unit do
  describe '.privilege?' do
    let(:user) { double('User') }

    before do
      stub_const('User', Class.new) unless defined?(User)
      allow(User).to receive(:current).and_return(user)
    end

    it 'delegates to user.privilege? with symbolized privilege' do
      expect(user).to receive(:privilege?).with(:manage_restricted_field_group_placeholders, nil).and_return(true)
      expect(described_class.privilege?(privilege: 'manage_restricted_field_group_placeholders', user: user)).to eq(true)
    end

    it 'uses default User.current when user not provided' do
      expect(user).to receive(:privilege?).with(:test_priv, nil).and_return(false)
      expect(described_class.privilege?(privilege: :test_priv)).to eq(false)
    end
  end
end
