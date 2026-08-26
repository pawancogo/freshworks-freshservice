# frozen_string_literal: true
require 'spec_helper'

describe AuditLog::Transformers::Base do

  it "should return deactivated" do
    new_user = FactoryBot.build(:user, name: 'jhony', deleted: true, delta: true)
    new_user.save
    dummy_entry =
      {
        "timestamp": 1517297949312,
        "action": "create",
        "actor": {
          "type": "0",
          "id": "1"
        },
        "content": {
          "type": "agent",
          "properties": {
            "actor": {
              "name": "bigtime"
            },
            "name": "hellboy",
            "email": "hellboy@gmail.com",
            "id": 13,
            "ip_address": "127.0.0.1",
            "user_id": new_user.id
          },
          "changes": {
            "id": [ 2, 1],
            "account_id": [ 2, 1 ]
          }
        }
      }
    allow_any_instance_of(User).to receive(:find_by).and_return(new_user)
    allow_any_instance_of(AuditLog::Transformers::Base).to receive(:transform_description).and_return(["Removed agent <strong>NJ Test(niran@yopmail.com)</strong> from <strong>HR workspace</strong>"])
    value = AuditLog::Transformers::Base.new(dummy_entry).transform
    expect(value[:object_state]).to eq("deactivated")
  end
  it "should return requester" do
    new_user = FactoryBot.build(:user, name: 'jhony', deleted: false, delta: true)
    new_user.save
    dummy_entry =
      {
        "timestamp": 1517297949312,
        "action": "create",
        "actor": {
          "type": "0",
          "id": "1"
        },
        "content": {
          "type": "agent",
          "properties": {
            "actor": {
              "name": "bigtime"
            },
            "name": "hellboy",
            "email": "hellboy@gmail.com",
            "id": 13,
            "ip_address": "127.0.0.1",
            "user_id": new_user.id
          },
          "changes": {
            "id": [ 2, 1],
            "account_id": [ 2, 1 ]
          }
        }
      }
    allow_any_instance_of(User).to receive(:find_by).and_return(new_user)
    allow_any_instance_of(AuditLog::Transformers::Base).to receive(:transform_description).and_return(["Removed agent <strong>NJ Test(niran@yopmail.com)</strong> from <strong>HR workspace</strong>"])
    value = AuditLog::Transformers::Base.new(dummy_entry).transform
    expect(value[:object_state]).to eq("requester")
  end
  it "should return forgotten" do
    new_user = FactoryBot.build(:user, name: 'jhony', deleted: true, delta: false)
    new_user.save
    dummy_entry =
      {
        "timestamp": 1517297949312,
        "action": "create",
        "actor": {
          "type": "0",
          "id": "1"
        },
        "content": {
          "type": "agent",
          "properties": {
            "actor": {
              "name": "bigtime"
            },
            "name": "hellboy",
            "email": "hellboy@gmail.com",
            "id": 13,
            "ip_address": "127.0.0.1",
            "user_id": new_user.id
          },
          "changes": {
            "id": [ 2, 1],
            "account_id": [ 2, 1 ]
          }
        }
      }
    allow_any_instance_of(User).to receive(:find_by).and_return(new_user)
    allow_any_instance_of(AuditLog::Transformers::Base).to receive(:transform_description).and_return(["Removed agent <strong>NJ Test(niran@yopmail.com)</strong> from <strong>HR workspace</strong>"])
    value = AuditLog::Transformers::Base.new(dummy_entry).transform
    expect(value[:object_state]).to eq("forgotten")
  end
  it "should return agent" do
    new_user = add_agent_to_account(@account, { first_name: Faker::Name.first_name, last_name: Faker::Name.last_name, email: Faker::Internet.email, active: false})
    dummy_entry =
      {
        "timestamp": 1517297949312,
        "action": "create",
        "actor": {
          "type": "0",
          "id": "1"
        },
        "content": {
          "type": "agent",
          "properties": {
            "actor": {
              "name": "bigtime"
            },
            "name": "hellboy",
            "email": "hellboy@gmail.com",
            "id": 13,
            "ip_address": "127.0.0.1",
            user_id: new_user.user_id
          },
          "changes": {
            "id": [ 2, 1],
            "account_id": [ 2, 1 ]
          }
        }
      }
    allow_any_instance_of(User).to receive(:find_by).and_return(new_user)
    allow_any_instance_of(AuditLog::Transformers::Base).to receive(:transform_description).and_return(["Removed agent <strong>NJ Test(niran@yopmail.com)</strong> from <strong>HR workspace</strong>"])
    value = AuditLog::Transformers::Base.new(dummy_entry).transform
    expect(value[:object_state]).to eq("agent")
  end

  it "should return the freshworks support label as 'Freshworks Support' for a freshworks agent" do
    fw_agent = add_agent(@account, { agent_type: Agent::FRESHWORKS_AGENT_TYPE })
    dummy_entry = {
      timestamp: 1517297949312,
      action: 'create',
      actor: {name: "#{fw_agent.name}", id: "#{fw_agent.id}", type: '0'},
      content: {
        type: 'agent',
        properties: {
          actor: {name: 'bigtime'},
          name: 'hellboy',
          email: 'hellboy@gmail.com',
          id: 13,
          ip_address: '127.0.0.1',
          user_id: 1
        },
        changes: {id: [2, 1], account_id: [2, 1]}
      }
    }
    allow_any_instance_of(User).to receive(:find_by).and_return(fw_agent)
    allow_any_instance_of(AuditLog::Transformers::Base).to receive(:transform_description).and_return(['Removed agent <strong>NJ Test(niran@yopmail.com)</strong> from <strong>HR workspace</strong>'])
    value = AuditLog::Transformers::Base.new(dummy_entry, { freshworks_agent_ids: @account.agents.freshworks_support_agents.pluck(:user_id) }).transform
    expect(value[:actor_name]).to eq(fw_agent.name)
    expect(value[:actor_id]).to eq(fw_agent.id.to_s)
    expect(value[:freshworks_support_label]).to eq(I18n.t('js_translations.fw_support_agent.title'))
  end

  it 'should return the freshworks support label as empty for non freshworks agent' do
    agent = add_agent(@account)
    dummy_entry = {
      timestamp: 1517297949312,
      action: 'create',
      actor: {name: "#{agent.name}", id: "#{agent.id}", type: '0'},
      content: {
        type: 'agent',
        properties: {
          actor: {name: 'bigtime'},
          name: 'hellboy',
          email: 'hellboy@gmail.com',
          id: 13,
          ip_address: '127.0.0.1',
          user_id: 1
        },
        changes: {id: [2, 1], account_id: [2, 1]}
      }
    }
    allow_any_instance_of(User).to receive(:find_by).and_return(agent)
    allow_any_instance_of(AuditLog::Transformers::Base).to receive(:transform_description).and_return(['Removed agent <strong>NJ Test(niran@yopmail.com)</strong> from <strong>HR workspace</strong>'])
    value = AuditLog::Transformers::Base.new(dummy_entry, { freshworks_agent_ids: @account.agents.freshworks_support_agents.pluck(:user_id) }).transform
    expect(value[:actor_name]).to eq(agent.name)
    expect(value[:actor_id]).to eq(agent.id.to_s)
    expect(value[:freshworks_support_label]).to eq('')
  end

  it "should return requester" do
    new_user = FactoryBot.build(:user, name: 'requester tst', deleted: false, delta: true)
    new_user.save
    dummy_entry = { actor: { name: 'Dinesh k', id: '98', type: '0' },
                     timestamp: 1696409418345,
                     object: { type: 'user', name:'bb bb', id: '109', workspace_display_id: 1},
                     account_id: '6957493695749369579',
                     content: {
                         changes: { string_uc02: [nil, "bb"], last_name: ["''", "bb"]},
                         properties: { first_name:'bb', name: 'bb bb', workspace_display_id: 1, id: new_user.id, last_name: 'bb', ip_address: '127.0.0.1', helpdesk_agent: false },
                         type: 'user'},
                     action: 'update'}
    allow_any_instance_of(User).to receive(:find_by).and_return(new_user)
    allow_any_instance_of(AuditLog::Transformers::Base).to receive(:transform_description).and_return(["Removed agent <strong>NJ Test(niran@yopmail.com)</strong> from <strong>HR workspace</strong>"])
    value = AuditLog::Transformers::Base.new(dummy_entry).transform
    expect(value[:object_state]).to eq("requester")
  end

  it "should return merged user" do
    new_user = FactoryBot.build(:user, name: 'merge tst', deleted: true, delta: true, string_uc04: '1')
    new_user.save
    dummy_entry = { actor: { name: 'Dinesh k', id: '98', type: '0' },
                    timestamp: 1696409418345,
                    object: { type: 'user', name:'bb bb', id: '109', workspace_display_id: 1},
                    account_id: '6957493695749369579',
                    content: {
                        changes: { email: ['bb@domain.com', nil], parent_name: [nil, 'aa'], deactivated: true, string_uc04: [nil, 108], parent_email: [nil, 'aa@domain.com'], email_changed: [false, true], emails: { added: ['bb@domain.com']}, deleted: [false, true] },
                        properties: { first_name:'bb', name: 'bb bb', workspace_display_id: 1, id: new_user.id, last_name: 'bb', ip_address: '127.0.0.1', helpdesk_agent: false },
                        type: 'user'},
                    action: 'update'}
    allow_any_instance_of(User).to receive(:find_by).and_return(new_user)
    allow_any_instance_of(AuditLog::Transformers::Base).to receive(:transform_description).and_return(["Removed agent <strong>NJ Test(niran@yopmail.com)</strong> from <strong>HR workspace</strong>"])
    value = AuditLog::Transformers::Base.new(dummy_entry).transform
    expect(value[:object_state]).to eq("merged_user")
  end

  describe '#get_department_name' do
    let(:transformer) { described_class.new({}) }
    it 'returns NONE when department_id is nil' do
      expect(transformer.get_department_name(nil)).to eq(AuditLog::Transformers::TransformerConstants::NONE)
    end

    it 'returns department name when department is found' do
      department = double('Department', name: 'HR')
      allow(::Account.current.departments).to receive(:find_by).with(id: 1).and_return(department)
      expect(transformer.get_department_name(1)).to eq('HR')
    end

    it 'returns deleted department message when department is not found' do
      allow(::Account.current.departments).to receive(:find_by).with(id: 1).and_return(nil)
      expect(transformer.get_department_name(1)).to eq(I18n.t("audit_log.jolt_common.description.deleted_department"))
    end
  end

  describe '#get_location_name' do
    let(:transformer) { described_class.new({}) }
    it 'returns NONE when location_id is nil' do
      expect(transformer.get_location_name(nil)).to eq(AuditLog::Transformers::TransformerConstants::NONE)
    end

    it 'returns location name when location is found' do
      location = double('Location', name: 'New York')
      allow(::Account.current.cmdb_locations).to receive(:find_by).with(id: 1).and_return(location)
      expect(transformer.get_location_name(1)).to eq('New York')
    end

    it 'returns deleted location message when location is not found' do
      allow(::Account.current.cmdb_locations).to receive(:find_by).with(id: 1).and_return(nil)
      expect(transformer.get_location_name(1)).to eq(I18n.t("audit_log.jolt_common.description.deleted_location"))
    end
  end

  describe '#get_group_name' do
    let(:transformer) { described_class.new({}) }
    it 'returns NONE when get_group_name is nil' do
      expect(transformer.get_group_name(nil)).to eq(AuditLog::Transformers::TransformerConstants::NONE)
    end

    it 'returns group name when group is found' do
      group = Account.current.groups.first
      expect(transformer.get_group_name(group.id)).to eq(group.name)
    end

    it 'returns group name when group is found for get_group_name' do
      group = Account.current.groups.first
      expect(transformer.get_group_names(group.id)).to eq(group.name)
    end

    it 'return multiple group names when group_ids is an array' do
      groups = Account.current.groups.first(2)
      group_ids = groups.map(&:id)
      expect(transformer.get_group_names(group_ids)).to eq(groups.map(&:name).join(', '))
    end

    it 'returns deleted group message when group is not found' do
      allow(::Account.current.cmdb_locations).to receive(:find_by).with(id: 1).and_return(nil)
      expect(transformer.get_location_name(1)).to eq(I18n.t("audit_log.jolt_common.description.deleted_location"))
    end

    it 'returns none when folder_id is nil' do
      expect(transformer.get_canned_response_folder_name(nil)).to eq(I18n.t("audit_log.jolt_common.description.none"))
    end

    it 'returns folder name when folder is found' do
      folder = double('Folder', display_name: 'General')
      allow(::Account.current.canned_response_folders).to receive(:find_by).with(id: 1).and_return(folder)
      expect(transformer.get_canned_response_folder_name(1)).to eq('General')
    end

    it 'returns deleted folder message when folder is not found' do
      allow(::Account.current.canned_response_folders).to receive(:find_by).with(id: 1).and_return(nil)
      expect(transformer.get_canned_response_folder_name(1)).to eq(I18n.t("audit_log.jolt_common.description.deleted_folder"))
    end
  end
end
