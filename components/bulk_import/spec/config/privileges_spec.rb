# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'BulkImport Privileges Configuration', type: :unit do
  around(:each) do |example|
    # Capture state BEFORE clearing — avoids lazy-let bug where .dup
    # runs after .clear and captures an empty hash.
    saved_privileges = Authority::Authorization::PrivilegeList.privileges.dup
    saved_privileges_by_name = Authority::Authorization::PrivilegeList.privileges_by_name.dup

    Authority::Authorization::PrivilegeList.privileges.clear
    Authority::Authorization::PrivilegeList.privileges_by_name.clear

    example.run
  ensure
    Authority::Authorization::PrivilegeList.privileges.clear
    Authority::Authorization::PrivilegeList.privileges_by_name.clear
    Authority::Authorization::PrivilegeList.privileges.merge!(saved_privileges)
    Authority::Authorization::PrivilegeList.privileges_by_name.concat(saved_privileges_by_name)
  end

  describe 'privileges.rb configuration' do
    it 'loads privileges configuration without error' do
      expect { load "#{BulkImport::Engine.root}/config/privileges.rb" }.not_to raise_error
    end

    context 'when privileges are loaded' do
      before do
        # Load the privileges configuration into the cleared state
        load "#{BulkImport::Engine.root}/config/privileges.rb"
      end
    end
  end
end
