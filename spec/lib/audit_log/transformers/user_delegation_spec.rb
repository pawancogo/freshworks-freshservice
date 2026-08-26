# frozen_string_literal: true

require 'spec_helper'

describe AuditLog::Transformers::UserDelegation, type: :integration do
  include UsersHelper
  let(:klass) { AuditLog::Transformers::UserDelegation }

  context "#transform_description" do
    let(:base_audit_entry) do
      {
        actor: { type: 0, id: @agent.user_id, name: @user.name },
        action: 'create',
        timestamp: (Time.current.to_f * 1000).to_i,
        account_id: @account.id.to_s,
        object: { type: 'itil_delegation' },
        content: {
          type: 'itil_delegation',
          properties: {
            actor: { name: @user.name },
            user_id: @user.id,
            delegatee_id: @delegate_user.id,
            start_date: '2025-11-08T00:00:00Z',
            end_date: '2025-11-17T23:59:59Z',
            has_end_date: 'true',
            id: 17,
            ip_address: '127.0.0.1',
            created_at: '2025-11-12T12:27:42Z',
            updated_at: '2025-11-12T12:27:42Z'
          },
          changes: {
            delegate_id: [nil, @delegate_user&.id || 2],
            start_date: [nil, '2025-11-08T00:00:00Z'],
            end_date: [nil, '2025-11-17T23:59:59Z'],
            notes: [nil, 'occasion']
          },
          system_changes: []
        }
      }
    end

    before(:each) do
      @account.make_current
      @user = add_test_agent(@account)
      @user.make_current
      @agent = @user.agent
      @delegate_user = add_test_agent(@account)
    end

    it "transforms delegation create with start_date and end_date" do
      audit_entry = base_audit_entry.deep_dup
      audit_entry[:content][:changes][:delegate_id] = [nil, @delegate_user.id]

      transformed = klass.new(audit_entry).transform_description
      expect(transformed.size).to be(4)
      expect(transformed.first).to include(@user.name)
      expect(transformed.first).to include(@delegate_user.name)
      expect(transformed.second).to include('Start Date')
      expect(transformed.third).to include('End Date')
    end

    it "transforms delegation update with end_date change" do
      audit_entry = base_audit_entry.deep_dup
      audit_entry[:action] = 'update'
      audit_entry[:content][:changes] = {
        end_date: ['2025-11-17T23:59:59Z', '2025-11-20T23:59:59Z']
      }

      transformed = klass.new(audit_entry).transform_description
      expect(transformed.size).to be(2)
      expect(transformed.first).to include(@user.name)
      expect(transformed.second).to include('End Date')
    end

    it "transforms delegation update with note change" do
      audit_entry = base_audit_entry.deep_dup
      audit_entry[:action] = 'update'
      audit_entry[:content][:changes] = {
        notes: ['occasion', 'occasion extend']
      }

      transformed = klass.new(audit_entry).transform_description
      expect(transformed.size).to be(2)
      expect(transformed.first).to include(@user.name)
      expect(transformed.second).to include('occasion')
    end

    it "transforms delegation destroy" do
      audit_entry = base_audit_entry.deep_dup
      audit_entry[:action] = 'destroy'
      audit_entry[:content][:changes] = {}

      transformed = klass.new(audit_entry).transform_description
      expect(transformed.size).to be(1)
      expect(transformed.first).to include(@user.name)
    end

    it "returns nil main_message for unknown action" do
      audit_entry = base_audit_entry.deep_dup
      audit_entry[:action] = 'unknown_action'
      audit_entry[:content][:changes] = {}

      transformed = klass.new(audit_entry).transform_description
      expect(transformed.compact).to be_empty
    end

    it "returns Forgotten User when user_id not found" do
      audit_entry = base_audit_entry.deep_dup
      audit_entry[:content][:properties][:user_id] = 99999
      audit_entry[:content][:properties].delete(:actor)
      audit_entry[:content][:changes][:delegate_id] = [nil, @delegate_user.id]

      transformed = klass.new(audit_entry).transform_description
      expect(transformed.first).to include('Forgotten User')
    end

    it "returns Forgotten User when delegate_id not found" do
      audit_entry = base_audit_entry.deep_dup
      audit_entry[:content][:changes][:delegate_id] = [nil, 99999]

      transformed = klass.new(audit_entry).transform_description
      expect(transformed.first).to include('Forgotten User')
    end

    it "transforms delegation update with note from properties when no note change" do
      audit_entry = base_audit_entry.deep_dup
      audit_entry[:action] = 'update'
      audit_entry[:content][:properties][:notes] = 'existing note'
      audit_entry[:content][:changes] = {
        end_date: ['2025-11-17T23:59:59Z', '2025-11-20T23:59:59Z']
      }

      transformed = klass.new(audit_entry).transform_description
      expect(transformed.size).to be(3)
      expect(transformed.last).to include('existing note')
    end

    it "uses delegatee_name from properties when available" do
      audit_entry = base_audit_entry.deep_dup
      audit_entry[:content][:properties][:delegatee_name] = 'Custom Delegatee Name'
      audit_entry[:content][:changes].delete(:delegate_id)

      transformed = klass.new(audit_entry).transform_description
      expect(transformed.first).to include('Custom Delegatee Name')
    end

    it "transforms create without end_date" do
      audit_entry = base_audit_entry.deep_dup
      audit_entry[:content][:changes].delete(:end_date)
      audit_entry[:content][:changes][:delegate_id] = [nil, @delegate_user.id]

      transformed = klass.new(audit_entry).transform_description
      expect(transformed.any? { |t| t.include?('Start Date') }).to be true
    end

    it "transforms create without notes" do
      audit_entry = base_audit_entry.deep_dup
      audit_entry[:content][:changes].delete(:notes)
      audit_entry[:content][:changes][:delegate_id] = [nil, @delegate_user.id]

      transformed = klass.new(audit_entry).transform_description
      expect(transformed.size).to be(3)
    end

    it "returns empty array for end_date_change when no end_date in changes" do
      audit_entry = base_audit_entry.deep_dup
      audit_entry[:action] = 'update'
      audit_entry[:content][:changes] = {
        notes: ['old note', 'new note']
      }

      transformed = klass.new(audit_entry).transform_description
      expect(transformed.none? { |t| t.include?('End Date') }).to be true
    end

    it "uses delegatee_id from properties when not in changes" do
      audit_entry = base_audit_entry.deep_dup
      audit_entry[:content][:changes].delete(:delegate_id)
      audit_entry[:content][:properties][:delegatee_id] = @delegate_user.id

      transformed = klass.new(audit_entry).transform_description
      expect(transformed.first).to include(@delegate_user.name)
    end

    it "returns empty for date_changes when action is not create" do
      audit_entry = base_audit_entry.deep_dup
      audit_entry[:action] = 'update'
      audit_entry[:content][:changes] = {}
      audit_entry[:content][:properties][:notes] = nil

      transformed = klass.new(audit_entry).transform_description
      expect(transformed.none? { |t| t.include?('Start Date') }).to be true
    end

    it "handles update with note from properties but no note changes" do
      audit_entry = base_audit_entry.deep_dup
      audit_entry[:action] = 'update'
      audit_entry[:content][:properties][:notes] = 'property note'
      audit_entry[:content][:changes] = {}

      transformed = klass.new(audit_entry).transform_description
      expect(transformed.last).to include('property note')
    end

    it "returns blank for note_change when note is blank on update" do
      audit_entry = base_audit_entry.deep_dup
      audit_entry[:action] = 'update'
      audit_entry[:content][:properties][:notes] = nil
      audit_entry[:content][:changes] = {}

      transformed = klass.new(audit_entry).transform_description
      expect(transformed.size).to be(1)
    end

    it "creates without start_date in changes" do
      audit_entry = base_audit_entry.deep_dup
      audit_entry[:content][:changes].delete(:start_date)
      audit_entry[:content][:changes][:delegate_id] = [nil, @delegate_user.id]

      transformed = klass.new(audit_entry).transform_description
      expect(transformed.none? { |t| t.include?('Start Date') }).to be true
    end

    it "note_change returns notes from changes on create" do
      audit_entry = base_audit_entry.deep_dup
      audit_entry[:content][:changes][:notes] = [nil, 'create note']
      audit_entry[:content][:changes][:delegate_id] = [nil, @delegate_user.id]

      transformed = klass.new(audit_entry).transform_description
      expect(transformed.last).to include('create note')
    end

    it "note_change uses notes from properties on update when no changes" do
      audit_entry = base_audit_entry.deep_dup
      audit_entry[:action] = 'update'
      audit_entry[:content][:properties][:notes] = 'from properties'
      audit_entry[:content][:changes] = {
        end_date: ['2025-11-17T23:59:59Z', '2025-11-20T23:59:59Z']
      }

      transformed = klass.new(audit_entry).transform_description
      expect(transformed.any? { |t| t.include?('from properties') }).to be true
    end

    it "uses delegatee_id from changes when delegate_id present" do
      audit_entry = base_audit_entry.deep_dup
      audit_entry[:content][:changes][:delegate_id] = [nil, @delegate_user.id]
      audit_entry[:content][:properties].delete(:delegatee_name)

      transformed = klass.new(audit_entry).transform_description
      expect(transformed.first).to include(@delegate_user.name)
    end
  end

  context "private methods" do
    before(:each) do
      @account.make_current
      @user = add_test_agent(@account)
      @user.make_current
      @agent = @user.agent
      @delegate_user = add_test_agent(@account)
    end

    describe "#date_changes" do
      it "returns empty array when action is not create" do
        audit_entry = {
          action: 'update',
          content: { properties: {}, changes: { start_date: [nil, '2025-11-08'] } }
        }
        transformer = klass.new(audit_entry)
        transformer.transform_description
        result = transformer.send(:date_changes, :update)
        expect(result).to eq([])
      end

      it "skips start_date when not in changes" do
        audit_entry = {
          action: 'create',
          content: { properties: {}, changes: { start_date: [nil, nil], end_date: [nil, '2025-11-17'] } }
        }
        transformer = klass.new(audit_entry)
        transformer.transform_description
        result = transformer.send(:date_changes, :create)
        expect(result.none? { |d| d.include?('Start Date') }).to be true
        expect(result.any? { |d| d.include?('End Date') }).to be true
      end

      it "skips end_date when not in changes" do
        audit_entry = {
          action: 'create',
          content: { properties: {}, changes: { start_date: [nil, '2025-11-08'], end_date: [nil, nil] } }
        }
        transformer = klass.new(audit_entry)
        transformer.transform_description
        result = transformer.send(:date_changes, :create)
        expect(result.any? { |d| d.include?('Start Date') }).to be true
        expect(result.none? { |d| d.include?('End Date') }).to be true
      end
    end

    describe "#end_date_change" do
      it "returns empty array when no end_date in changes" do
        audit_entry = {
          action: 'update',
          content: { properties: {}, changes: {} }
        }
        transformer = klass.new(audit_entry)
        transformer.transform_description
        result = transformer.send(:end_date_change)
        expect(result).to eq([])
      end
    end

    describe "#note_change" do
      it "returns empty array when note is blank" do
        audit_entry = {
          action: 'update',
          content: { properties: { notes: nil }, changes: { notes: [nil, nil] } }
        }
        transformer = klass.new(audit_entry)
        transformer.transform_description
        result = transformer.send(:note_change, :update)
        expect(result).to eq([])
      end

      it "returns empty array when note is empty string" do
        audit_entry = {
          action: 'create',
          content: { properties: {}, changes: { notes: [nil, ''] } }
        }
        transformer = klass.new(audit_entry)
        transformer.transform_description
        result = transformer.send(:note_change, :create)
        expect(result).to eq([])
      end

      it "uses delegation_properties notes when changes notes is nil on update" do
        audit_entry = {
          action: 'update',
          content: { properties: { notes: 'property note value' }, changes: {} }
        }
        transformer = klass.new(audit_entry)
        transformer.transform_description
        result = transformer.send(:note_change, :update)
        expect(result.first).to include('property note value')
      end

      it "uses changes notes over properties notes on update when both present" do
        audit_entry = {
          action: 'update',
          content: { properties: { notes: 'property note' }, changes: { notes: ['old', 'change note'] } }
        }
        transformer = klass.new(audit_entry)
        transformer.transform_description
        result = transformer.send(:note_change, :update)
        expect(result.first).to include('change note')
      end

      it "returns notes from changes on create action" do
        audit_entry = {
          action: 'create',
          content: { properties: {}, changes: { notes: [nil, 'created note'] } }
        }
        transformer = klass.new(audit_entry)
        transformer.transform_description
        result = transformer.send(:note_change, :create)
        expect(result.first).to include('created note')
      end
    end

    describe "#object_name" do
      it "returns user_name from properties" do
        audit_entry = {
          action: 'create',
          content: { properties: { user_name: 'Test User Name' }, changes: {} }
        }
        transformer = klass.new(audit_entry)
        transformer.transform_description
        result = transformer.send(:object_name, {})
        expect(result).to eq('Test User Name')
      end
    end
  end
end
