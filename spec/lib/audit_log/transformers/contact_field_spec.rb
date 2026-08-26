# frozen_string_literal: true
require 'spec_helper'
load 'support/audit_log/user_helper.rb'

RSpec.describe AuditLog::Transformers::ContactField do
  include RolesHelper
  let(:klass) { AuditLog::Transformers::ContactField }

  context "contact_field" do

    before_all do
      @admin_roles = []
      (1..8).each  do |n|
        @admin_roles << create_role({ name: "Admin role #{n}", role_type: Role::ROLE_TYPES[:admin] })
      end
      @user_field_group1 = UserFieldGroup.create!(label: 'test fg 1', visibility: UserFieldGroup::visibilities[:specific_admins], view_access_role_ids: [@admin_roles[0].id, @admin_roles[1].id], edit_access_role_ids: [@admin_roles[2].id, @admin_roles[3].id])
      @user_field_group2 = UserFieldGroup.create!(label: 'test fg 2', visibility: UserFieldGroup::visibilities[:specific_admins], view_access_role_ids: [@admin_roles[4].id, @admin_roles[5].id], edit_access_role_ids: [@admin_roles[6].id, @admin_roles[7].id])
    end

    before do
      allow_any_instance_of(Account).to receive(:current).and_return(@account.make_current)
    end

    it "transforms config create" do
      response = random_user_field_response('create')
      transformed = klass.new(response).transform
      expect(transformed[:action]).to match('Create')
      expect(transformed[:changes].to_s).to include('Added')
    end

    it "transforms config update" do
      response = random_user_field_response('update')
      transformed = klass.new(response).transform
      expect(transformed[:action]).to match('Update')
      expect(transformed[:changes].to_s).to include('Modified')
    end

    it "transforms config delete" do
      response = random_user_field_response('delete')
      transformed = klass.new(response).transform
      expect(transformed[:action]).to match('Delete')
      expect(transformed[:changes].to_s).to include('Deleted')
    end

    it "transforms config without flag" do
      allow_any_instance_of(::Account).to receive(:old_sandbox?).and_return(true)
      response = random_user_field_response('delete')
      transformed = klass.new(response).transform
      expect(transformed).to eq(nil)
    end

    it "transforms config with negative case" do
      response = random_user_field_response('update', { "label":[ 'Test_field2', nil ], "user_field_group_id": [ nil,  @user_field_group2.id] } )
      transformed = klass.new(response).transform
      expect(transformed[:changes].to_s).to include('Modified')
    end

    it "transforms config with deleted properties case" do
      response = random_user_field_response('delete')
      response[:content][:properties][:deleted] = true
      transformed = klass.new(response).transform
      expect(transformed[:changes].to_s).to include('Deleted')
    end

    it "transforms config with with invalid action" do
      response = random_user_field_response('invalid')
      transformed = klass.new(response).transform
      expect(transformed).to eq(nil)
    end
  end
end
