# frozen_string_literal: true
require 'spec_helper'
load 'support/audit_log/user_helper.rb'

RSpec.describe AuditLog::Transformers::UserFieldGroup do
  include RolesHelper
  let(:klass) { AuditLog::Transformers::UserFieldGroup }

  context "user_field_group" do

    before do
      allow_any_instance_of(Account).to receive(:current).and_return(@account.make_current)
    end

    it "transforms config create" do
      response = random_user_field_group_response('create')
      transformed = klass.new(response).transform
      expect(transformed[:action]).to match('Create')
      expect(transformed[:changes].to_s).to include('Created')
    end

    it "transforms config update" do
      response = random_user_field_group_response('update')
      transformed = klass.new(response).transform
      expect(transformed[:action]).to match('Update')
      expect(transformed[:changes].to_s).to include('Modified')
    end

    it "transforms config delete" do
      response = random_user_field_group_response('destroy')
      transformed = klass.new(response).transform
      expect(transformed[:action]).to match('Deleted')
      expect(transformed[:changes].to_s).to include('Deleted')
    end

    it "transforms config without flag" do
      allow_any_instance_of(::Account).to receive(:old_sandbox?).and_return(true)
      response = random_user_field_group_response('delete')
      transformed = klass.new(response).transform
      expect(transformed).to eq(nil)
    end

    it "transforms config with with invalid action" do
      response = random_user_field_group_response('invalid')
      transformed = klass.new(response).transform
      expect(transformed).to eq(nil)
    end

    it "transforms config update invalid confid" do
      changes = { "label": ["Testfshaksjasas12", nil] }
      response = random_user_field_group_response('update', changes)
      transformed = klass.new(response).transform
      expect(transformed[:action]).to match('Update')
      expect(transformed[:changes].to_s).to include('Modified')
    end
  end
end
