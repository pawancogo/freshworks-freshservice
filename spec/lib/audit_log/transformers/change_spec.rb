require 'spec_helper'
load 'support/audit_log/change_helper.rb'

RSpec.describe AuditLog::Transformers::ChangeConfig do
  include WorkspacesHelper
	let(:klass) { AuditLog::Transformers::ChangeConfig }

	context "change_field" do
    it "transforms config create" do
      response = random_change_field_response('create')
      transformed = klass.new(response).transform
      expect(transformed[:action]).to match('Create')
      expect(transformed[:changes].to_s).to include('Added')
    end

    it "transforms config update" do
      response = random_change_field_response('update')
      transformed = klass.new(response).transform
      expect(transformed[:action]).to match('Update')
      expect(transformed[:changes].to_s).to include('edits')
    end

    it "transforms config delete" do
      response = random_change_field_response('delete')
      transformed = klass.new(response).transform
      expect(transformed[:action]).to match('Delete')
      expect(transformed[:changes].to_s).to include('Deleted')
    end
  end

  context "change_lifecycle" do
    it "transforms status activated" do
      response = random_change_lifecycle_response('status', 'active')
      transformed = klass.new(response).transform
      transformed[:changes].to_s.should match(%r{#{"enabled"}}i)
    end

    it "transforms status inactive" do
      response = random_change_lifecycle_response('status', 'inactive')
      transformed = klass.new(response).transform
      transformed[:changes].to_s.should match(%r{#{"disabled"}}i)
    end

    it "transforms status published" do
      response = random_change_lifecycle_response('status', 'published')
      transformed = klass.new(response).transform
      transformed[:changes].to_s.should match(%r{#{"published"}}i)
    end

    it "transforms added status" do
      response = random_change_lifecycle_response('state_list', 'added')
      transformed = klass.new(response).transform
      transformed[:changes].to_s.should match(%r{#{"added a new status"}}i)
    end

    it "transforms removed status" do
      response = random_change_lifecycle_response('state_list', 'removed')
      transformed = klass.new(response).transform
      transformed[:changes].to_s.should match(%r{#{"deleted the status"}}i)
    end

    it "transforms reordered state" do
      response = random_change_lifecycle_response('reordered_states')
      transformed = klass.new(response).transform
      transformed[:changes].to_s.should match(%r{#{"reordered the status"}}i)
    end

    it "transforms added transition" do
      response = random_change_lifecycle_response('state_transitions', 'added')
      transformed = klass.new(response).transform
      transformed[:changes].to_s.should match(%r{#{"added a new transition"}}i)
    end

    it "transforms removed transition" do
      response = random_change_lifecycle_response('state_transitions', 'removed')
      transformed = klass.new(response).transform
      transformed[:changes].to_s.should match(%r{#{"removed a transition"}}i)
    end

    it "transforms updated fields" do
      response = random_change_lifecycle_response('state_properties')
      transformed = klass.new(response).transform
      transformed[:changes].to_s.should match(%r{#{"updated some field"}}i)
    end

    it 'should return nil if the data is not valid' do
      response = {
        actor: { type: '0', id: @agent.id, name: @agent.name },
        action: 'update', content: {
          type: 'change_lifecycle',
          properties: {
            id: '1',
            name: Faker::Name.name,
          },
          changes: { status: [2, 3] }
        }
      }
      transformed = klass.new(response).transform
      transformed.should be nil
    end
  end

  context "ESM change_lifecycle" do
    it "transforms updated fields should include global workspace" do
      @account.make_current

      response = random_change_lifecycle_response('state_properties')
      transformed = klass.new(response).transform[:workspace]
      transformed.should_not be_nil
      transformed[:workspace_id].should be_eql(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)

    end
  end
end