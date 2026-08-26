require 'spec_helper'
require 'cmdb'
load 'support/audit_log/agent_helper.rb'

describe AuditLog::Transformers::Agent do
  include GroupHelper
  include WorkspacesHelper
  include Itil::BusinessObject::DateTimeHelper
  let(:agents_enhanced_proxy) { get_enhanced_agents_proxy }
  let(:agents_enhanced_proxy_safe) { get_enhanced_agents_proxy_safe }
  let_it_be(:agents_proxy) { get_agents_proxy }
  let(:klass) { AuditLog::Transformers::Agent }
  let(:dummy_group) {create_group(@account, {:ticket_assign_type => 1, :name =>  Faker::Name.name})}
  let(:dummy_role) { @account.roles.find_by(name: SpecConstants::PROJECT_MANAGER) }

  context "#transform_description" do

    before(:each) do
      @account.users.find_by(id: get_agents_proxy.values.first.user_id).make_current unless User.current
    end

    it "transforms creation" do
      associated_object = { role_id: dummy_role.id, role_name: dummy_role.name }
      hypertrail_response = mock_agent_response(agents_proxy, 'create', { associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        agent_info = agents_proxy.values.first
        agent_type = (agent_info[:occasional] ? I18n.t('agent.occasional') : I18n.t('agent.full_time'))
        user = @account.users.find_by(id: agent_info.user_id)
        expect(transformed.first.join('')).to eq(I18n.t("audit_log.agent.description_audit_enhanced.creation_with_role", agent_name: user.name, agent_type: agent_type.downcase, agent_email: user.email, role_names: dummy_role.name ))
      end
    end

    it "transforms creation from base" do
      associated_object = { role_id: dummy_role.id, role_name: dummy_role.name }
      hypertrail_response = mock_agent_response(agents_proxy, 'create', { associated_object: associated_object })
      hypertrail_response['data'] = hypertrail_response[:data]
      expect(AuditLog::Transformer.new(hypertrail_response).transform).should_not be_nil
    end

    it "transforms creation from base unknown type" do
      associated_object = { role_id: dummy_role.id, role_name: dummy_role.name }
      hypertrail_response = mock_agent_response(agents_proxy, 'create', { associated_object: associated_object })
      hypertrail_response['data'] = hypertrail_response[:data]
      hypertrail_response['data'].first[:content][:type] = 'test'
      expect(AuditLog::Transformer.new(hypertrail_response).transform).should_not be_nil
    end

    it "transforms creation from base negative case" do
      associated_object = { role_id: dummy_role.id, role_name: dummy_role.name }
      hypertrail_response = mock_agent_response(agents_proxy, 'create', { associated_object: associated_object })
      hypertrail_response['data'] = hypertrail_response[:data]
      allow_any_instance_of(AuditLog::Transformers::Agent).to receive(:transform).and_return(nil)
      expect(AuditLog::Transformer.new(hypertrail_response).transform).should_not be_nil
    end

    it "transforms creation occational agent" do
      associated_object = { role_id: dummy_role.id, role_name: dummy_role.name }
      hypertrail_response = mock_agent_response(agents_proxy, 'create', { associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        entry[:content][:properties][:occasional] = true
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        agent_info = agents_proxy.values.first
        agent_info.occasional = true
        agent_type = (agent_info[:occasional] ? I18n.t('agent.occasional') : I18n.t('agent.full_time'))
        user = @account.users.find_by(id: agent_info.user_id)
        expect(transformed.first.join('')).to eq(I18n.t("audit_log.agent.description_audit_enhanced.creation_with_role", agent_name: user.name, agent_type: agent_type.downcase, agent_email: user.email, role_names: dummy_role.name ))
      end
    end

    it "transforms creation with business_agent_type_addon" do
      allow_any_instance_of(Account).to receive(:business_agent_type_addon?).and_return(true)
      associated_object = { role_id: dummy_role.id, role_name: dummy_role.name }
      hypertrail_response = mock_agent_response(agents_proxy, 'create', { associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        agent_info = agents_proxy.values.first
        agent_type = (agent_info[:occasional] ? I18n.t('agent.occasional') : I18n.t('agent.full_time'))
        user = @account.users.find_by(id: agent_info.user_id)
        license_type = I18n.t("audit_log.agent.description_audit_enhanced.#{agent_info.license_type}")
        expect(transformed.first.join('')).to eq(I18n.t("audit_log.agent.description_audit_enhanced.creation_addon_with_role", agent_name: user.name, agent_type: agent_type.downcase, agent_email: user.email, role_names: dummy_role.name, license_type: license_type ))
      end
    end

    it "transforms creation without role if audit_log_enhancements" do
      role_agent_proxy = get_agents_proxy(1, { user_roles_attributes: []})
      hypertrail_response = mock_agent_response(role_agent_proxy, 'create')
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        agent_info = role_agent_proxy.values.first
        agent_type = (agent_info[:occasional] ? I18n.t('agent.occasional') : I18n.t('agent.full_time'))
        user = @account.users.find_by(id: agent_info.user_id)
        expect(transformed.first.join('')).to eq(I18n.t("audit_log.agent.description_audit_enhanced.creation_without_role", agent_name: user.name, agent_type: agent_type.downcase, agent_email: user.email ))
      end
    end

    it "transforms creation without role if audit_log_enhancements with business_agent_type_addon" do
      allow_any_instance_of(Account).to receive(:business_agent_type_addon?).and_return(true)
      role_agent_proxy = get_agents_proxy(1, { user_roles_attributes: []})
      hypertrail_response = mock_agent_response(role_agent_proxy, 'create')
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        agent_info = role_agent_proxy.values.first
        agent_type = (agent_info[:occasional] ? I18n.t('agent.occasional') : I18n.t('agent.full_time'))
        user = @account.users.find_by(id: agent_info.user_id)
        license_type = I18n.t("audit_log.agent.description_audit_enhanced.#{agent_info.license_type}")
        expect(transformed.first.join('')).to eq(I18n.t("audit_log.agent.description_audit_enhanced.creation_addon_without_role", agent_name: user.name, agent_type: agent_type.downcase, agent_email: user.email, license_type: license_type ))
      end
    end

    it "transforms creation without role without audit_log_enhancements" do
      role_agent_proxy = get_agents_proxy(1, { user_roles_attributes: []})
      hypertrail_response = mock_agent_response(role_agent_proxy, 'create')
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        agent_info = role_agent_proxy.values.first
        agent_type = (agent_info[:occasional] ? I18n.t('agent.occasional') : I18n.t('agent.full_time'))
        user = @account.users.find_by(id: agent_info.user_id)
        expect(transformed.first.join('')).to eq(I18n.t("audit_log.agent.description_audit_enhanced.creation_without_role", agent_name: user.name, agent_type: agent_type.downcase, agent_email: user.email ))
      end
    end

    it "transforms creation without role without audit_log_enhancements with business_agent_type_addon" do
      allow_any_instance_of(Account).to receive(:business_agent_type_addon?).and_return(true)
      role_agent_proxy = get_agents_proxy(1, { user_roles_attributes: []})
      hypertrail_response = mock_agent_response(role_agent_proxy, 'create')
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        agent_info = role_agent_proxy.values.first
        agent_type = (agent_info[:occasional] ? I18n.t('agent.occasional') : I18n.t('agent.full_time'))
        user = @account.users.find_by(id: agent_info.user_id)
        license_type = I18n.t("audit_log.agent.description_audit_enhanced.#{agent_info.license_type}")
        expect(transformed.first.join('')).to eq(I18n.t("audit_log.agent.description_audit_enhanced.creation_addon_without_role", agent_name: user.name, agent_type: agent_type.downcase, agent_email: user.email, license_type: license_type ))
      end
    end

    it "transforms 'signature' create" do
      new_signature = Faker::Lorem.characters(number: 30)
      associated_object = { role_id: dummy_role.id, role_name: dummy_role.name, signature_html: new_signature }
      hypertrail_response = mock_agent_response(agents_proxy, 'create', { associated_object: associated_object, update: 'signature_html' })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to eq(2)
        agent_type = I18n.t('agent.full_time').downcase
        humanized_changes = []
        humanized_changes << I18n.t("audit_log.agent.description_audit_enhanced.creation_with_role",  agent_name: 'dummy_name', agent_type: agent_type.downcase, agent_email: 'dummy123@example.net', role_names: dummy_role.name )
        humanized_changes << I18n.t("audit_log.agent.description_audit_enhanced.signature_update_summary")
        expect(transformed.second).to eq(humanized_changes.second)
      end
    end

    it "transforms 'signature' create" do
      new_signature = "<p><br></p>"
      associated_object = { role_id: dummy_role.id, role_name: dummy_role.name, signature_html: new_signature }
      hypertrail_response = mock_agent_response(agents_proxy, 'create', { associated_object: associated_object, update: 'signature_html' })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to eq(1)
        agent_type = I18n.t('agent.full_time').downcase
        humanized_changes = []
        humanized_changes << I18n.t("audit_log.agent.description_audit_enhanced.creation_with_role",  agent_name: 'dummy_name', agent_type: agent_type.downcase, agent_email: 'dummy123@example.net', role_names: dummy_role.name )
        humanized_changes << I18n.t("audit_log.agent.description_audit_enhanced.signature_update_summary") if new_signature.delete("<p><br></p>").present?
        expect(transformed.second).to eq(humanized_changes.second)
      end
    end

    it "transforms 'job_title' create" do
      new_title = Faker::Name.prefix
      associated_object = { role_id: dummy_role.id, role_name: dummy_role.name, job_title: new_title }
      hypertrail_response = mock_agent_response(agents_proxy, 'create', { associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to eq(2)
        agent_type = I18n.t('agent.full_time').downcase
        humanized_changes = []
        humanized_changes << I18n.t("audit_log.agent.description_audit_enhanced.creation_with_role",  agent_name: 'dummy_name', agent_type: agent_type.downcase, agent_email: 'dummy123@example.net', role_names: dummy_role.name )
        old_title = I18n.t("activities.none")
        humanized_changes << I18n.t("audit_log.agent.description_audit_enhanced.title_update",  old_title: old_title, new_title: new_title )
        expect(transformed.second).to eq(humanized_changes.second)
      end
    end

    it "transforms 'phone' create" do
      new_phone_no = Faker::PhoneNumber.phone_number
      associated_object = { role_id: dummy_role.id, role_name: dummy_role.name, phone: new_phone_no }
      hypertrail_response = mock_agent_response(agents_proxy, 'create', { associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to eq(2)
        humanized_changes = []
        agent_info = { agent_name: 'dummy_name', agent_type: I18n.t('agent.full_time').downcase, agent_email: 'dummy123@example.net', role_names: dummy_role.name }
        humanized_changes << I18n.t("audit_log.agent.description_audit_enhanced.creation_with_role", **agent_info)
        old_phone_no = I18n.t("activities.none")
        humanized_changes << I18n.t("audit_log.agent.description_audit_enhanced.work_phone_update",  old_phone_no: old_phone_no, new_phone_no: new_phone_no )
        expect(transformed.second).to eq(humanized_changes.second)
      end
    end

    it "transforms 'mobile' create" do
      new_mobile = Faker::PhoneNumber.cell_phone
      associated_object = { role_id: dummy_role.id, role_name: dummy_role.name, mobile: new_mobile }
      hypertrail_response = mock_agent_response(agents_proxy, 'create', { associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to eq(2)
        humanized_changes = []
        agent_info = { agent_name: 'dummy_name', agent_type: I18n.t('agent.full_time').downcase, agent_email: 'dummy123@example.net', role_names: dummy_role.name }
        humanized_changes << I18n.t("audit_log.agent.description_audit_enhanced.creation_with_role", **agent_info)
        old_mobile = I18n.t("activities.none")
        humanized_changes << I18n.t("audit_log.agent.description_audit_enhanced.mobile_phone_update",  old_mobile: old_mobile, new_mobile: new_mobile )
        expect(transformed.second).to eq(humanized_changes.second)
      end
    end

    it "transforms 'scoreboard_level' create" do
      new_level = @account.scoreboard_levels.new(name: 'Beginner')
      new_level.save
      associated_object = { role_id: dummy_role.id, role_name: dummy_role.name, scoreboard_level: new_level.name }
      hypertrail_response = mock_agent_response(agents_proxy, 'create', { associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to eq(2)
        humanized_changes = []
        agent_info = { agent_name: 'dummy_name', agent_type: I18n.t('agent.full_time').downcase, agent_email: 'dummy123@example.net', role_names: dummy_role.name }
        humanized_changes << I18n.t("audit_log.agent.description_audit_enhanced.creation_with_role", **agent_info)
        humanized_changes << I18n.t("audit_log.agent.description_audit_enhanced.level_create",  level: new_level.name )
        expect(transformed.second).to eq(humanized_changes.second)
      end
    end

    it "transforms 'time_zone' create" do
      new_time_zone = Faker::Address.time_zone
      associated_object = { role_id: dummy_role.id, role_name: dummy_role.name, time_zone: new_time_zone }
      hypertrail_response = mock_agent_response(agents_proxy, 'create', { associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to eq(2)
        humanized_changes = []
        agent_info = { agent_name: 'dummy_name', agent_type: I18n.t('agent.full_time').downcase, agent_email: 'dummy123@example.net', role_names: dummy_role.name }
        humanized_changes << I18n.t("audit_log.agent.description_audit_enhanced.creation_with_role", **agent_info)
        humanized_changes << I18n.t("audit_log.agent.description_audit_enhanced.time_zone_create",  time_zone: new_time_zone )
        expect(transformed.second).to eq(humanized_changes.second)
      end
    end

    it "transforms 'time_format' create" do
      new_time_format = '12h'
      associated_object = { role_id: dummy_role.id, role_name: dummy_role.name, time_format: new_time_format }
      hypertrail_response = mock_agent_response(agents_proxy, 'create', { associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to eq(2)
        humanized_changes = []
        agent_info = { agent_name: 'dummy_name', agent_type: I18n.t('agent.full_time').downcase, agent_email: 'dummy123@example.net', role_names: dummy_role.name }
        humanized_changes << I18n.t("audit_log.agent.description_audit_enhanced.creation_with_role", **agent_info)
        humanized_changes << I18n.t("audit_log.agent.description_audit_enhanced.time_format_create",  time_format: new_time_format.chomp('h') + "-#{I18n.t("date.hour").capitalize}" )
        expect(transformed.second).to eq(humanized_changes.second)
      end
    end

    it "transforms 'language' create" do
      new_language = FactoryBot.build(:user, name: 'jhony')
      new_language.save
      associated_object = { role_id: dummy_role.id, role_name: dummy_role.name, language: new_language.language }
      hypertrail_response = mock_agent_response(agents_proxy, 'create', { associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to eq(2)
        humanized_changes = []
        agent_info = { agent_name: 'dummy_name', agent_type: I18n.t('agent.full_time').downcase, agent_email: 'dummy123@example.net', role_names: dummy_role.name }
        humanized_changes << I18n.t("audit_log.agent.description_audit_enhanced.creation_with_role", **agent_info)
        humanized_changes << I18n.t("audit_log.agent.description_audit_enhanced.language_create",  language: Language.by_code(new_language.language)&.name )
        expect(transformed.second).to eq(humanized_changes.second)
      end
    end

    it "transforms 'language' create" do
      new_language = 'xyz'
      associated_object = { role_id: dummy_role.id, role_name: dummy_role.name, language: new_language }
      hypertrail_response = mock_agent_response(agents_proxy, 'create', { associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to eq(2)
        humanized_changes = []
        agent_info = { agent_name: 'dummy_name', agent_type: I18n.t('agent.full_time').downcase, agent_email: 'dummy123@example.net', role_names: dummy_role.name }
        humanized_changes << I18n.t("audit_log.agent.description_audit_enhanced.creation_with_role", **agent_info)
        humanized_changes << I18n.t("audit_log.agent.description_audit_enhanced.language_create",  language: Language.by_code(new_language)&.name )
        expect(transformed.second).to eq(humanized_changes.second)
      end
    end

    it "transforms 'vip_user' create" do
      new_vip_status = true
      associated_object = { role_id: dummy_role.id, role_name: dummy_role.name, vip_user: new_vip_status }
      hypertrail_response = mock_agent_response(agents_proxy, 'create', { associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to eq(2)
        humanized_changes = []
        agent_info = { agent_name: 'dummy_name', agent_type: I18n.t('agent.full_time').downcase, agent_email: 'dummy123@example.net', role_names: dummy_role.name }
        humanized_changes << I18n.t("audit_log.agent.description_audit_enhanced.creation_with_role", **agent_info)
        humanized_changes << I18n.t("audit_log.agent.description_audit_enhanced.mark_as_vip_create",  status: new_vip_status ? I18n.t("itil.probe.yes_btn") : I18n.t("itil.probe.no_btn") )
        expect(transformed.second).to eq(humanized_changes.second)
      end
    end

    it "transforms 'vip_user' create" do
      new_vip_status = false
      associated_object = { role_id: dummy_role.id, role_name: dummy_role.name, vip_user: new_vip_status }
      hypertrail_response = mock_agent_response(agents_proxy, 'create', { associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to eq(2)
        humanized_changes = []
        agent_info = { agent_name: 'dummy_name', agent_type: I18n.t('agent.full_time').downcase, agent_email: 'dummy123@example.net', role_names: dummy_role.name }
        humanized_changes << I18n.t("audit_log.agent.description_audit_enhanced.creation_with_role", **agent_info)
        humanized_changes << I18n.t("audit_log.agent.description_audit_enhanced.mark_as_vip_create",  status: new_vip_status ? I18n.t("itil.probe.yes_btn") : I18n.t("itil.probe.no_btn") )
        expect(transformed.second).to eq(humanized_changes.second)
      end
    end

    it "transforms agent 'api_key_enabled' enabled create" do
      api_key_enabled = true
      associated_object = { role_id: dummy_role.id, role_name: dummy_role.name, api_key_enabled: api_key_enabled }
      hypertrail_response = mock_agent_response(agents_proxy, 'create', { associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to eq(2)
        humanized_changes = []
        agent_info = { agent_name: 'dummy_name', agent_type: I18n.t('agent.full_time').downcase, agent_email: 'dummy123@example.net', role_names: dummy_role.name }
        humanized_changes << I18n.t("audit_log.agent.description_audit_enhanced.creation_with_role", **agent_info)
        humanized_changes << I18n.t("audit_log.agent.description_audit_enhanced.api_key_enabled_create",  status: api_key_enabled ? I18n.t("itil.probe.yes_btn") : I18n.t("itil.probe.no_btn") )
        expect(transformed.second).to eq(humanized_changes.second)
      end
    ensure
    end

    it "transforms agent 'api_key_enabled' disabled create" do
      api_key_enabled = false
      associated_object = { role_id: dummy_role.id, role_name: dummy_role.name, api_key_enabled: api_key_enabled }
      hypertrail_response = mock_agent_response(agents_proxy, 'create', { associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to eq(2)
        humanized_changes = []
        agent_info = { agent_name: 'dummy_name', agent_type: I18n.t('agent.full_time').downcase, agent_email: 'dummy123@example.net', role_names: dummy_role.name }
        humanized_changes << I18n.t("audit_log.agent.description_audit_enhanced.creation_with_role", **agent_info)
        humanized_changes << I18n.t("audit_log.agent.description_audit_enhanced.api_key_enabled_create",  status: api_key_enabled ? I18n.t("itil.probe.yes_btn") : I18n.t("itil.probe.no_btn") )
        expect(transformed.second).to eq(humanized_changes.second)
      end
    ensure
    end

    it "transforms agent 'api_key_enabled' enabled update" do
      user = FactoryBot.build(:user, api_key_enabled: true)
      user.save
      hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'api_key_enabled_update', associated_object: {api_key_enabled: user.api_key_enabled}})
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to eq(1)
        user_id = agents_proxy.values.first.user_id
        old_api_status = @account.users.find_by(id: user_id).api_key_enabled
        expect(transformed.first).to eq(I18n.t("audit_log.agent.description_audit_enhanced.api_key_enabled_update", old_status: if old_api_status then "Yes" else "No" end, new_status: if user.api_key_enabled then "Yes" else "No" end))
      end
    end

    it "transforms agent 'api_key_enabled' disabled update" do
      user = FactoryBot.build(:user, api_key_enabled: false)
      user.save
      proxy_agent = agents_proxy
      user_id = proxy_agent.values.first.user_id
      proxy_user = @account.all_users.find user_id
      proxy_user.api_key_enabled = true
      proxy_user.save(validate: false)
      hypertrail_response = mock_agent_response(proxy_agent, 'update', { update: 'api_key_enabled_update', associated_object: {api_key_enabled: user.api_key_enabled}})
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to eq(1)
        old_api_status = @account.users.find_by(id: user_id).api_key_enabled
        expect(transformed.first).to eq(I18n.t("audit_log.agent.description_audit_enhanced.api_key_enabled_update", old_status: if old_api_status then "Yes" else "No" end, new_status: if user.api_key_enabled then "Yes" else "No" end))
      end
    end

    it "transforms 'location_name' create" do
      new_location = FactoryBot.build(:cmdb_location, name: 'us')
      new_location.save
      associated_object = { role_id: dummy_role.id, role_name: dummy_role.name, location_name: new_location.name }
      hypertrail_response = mock_agent_response(agents_proxy, 'create', { associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to eq(2)
        humanized_changes = []
        agent_info = { agent_name: 'dummy_name', agent_type: I18n.t('agent.full_time').downcase, agent_email: 'dummy123@example.net', role_names: dummy_role.name }
        humanized_changes << I18n.t("audit_log.agent.description_audit_enhanced.creation_with_role", **agent_info)
        humanized_changes << I18n.t("audit_log.agent.description_audit_enhanced.location_create",  location: new_location.name )
        expect(transformed.second).to eq(humanized_changes.second)
      end
    end

    it "transforms 'department_names' create" do
      new_department = %w[IT HR]
      associated_object = { role_id: dummy_role.id, role_name: dummy_role.name, department_names: new_department }
      hypertrail_response = mock_agent_response(agents_proxy, 'create', { associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to eq(2)
        humanized_changes = []
        agent_info = { agent_name: 'dummy_name', agent_type: I18n.t('agent.full_time').downcase, agent_email: 'dummy123@example.net', role_names: dummy_role.name }
        humanized_changes << I18n.t("audit_log.agent.description_audit_enhanced.creation_with_role", **agent_info)
        humanized_changes << I18n.t("audit_log.agent.description_audit_enhanced.department_create",  department: new_department.to_a.join(", ") )
        expect(transformed.second).to eq(humanized_changes.second)
      end
    end

    it "transforms 'department_names' create with IT/HR departments " do
      allow_any_instance_of(Account).to receive(:msp_enabled?).and_return(true)
      new_department = %w[IT HR]
      associated_object = { role_id: dummy_role.id, role_name: dummy_role.name, department_names: new_department }
      hypertrail_response = mock_agent_response(agents_proxy, 'create', { associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to eq(2)
        humanized_changes = []
        agent_info = { agent_name: 'dummy_name', agent_type: I18n.t('agent.full_time').downcase, agent_email: 'dummy123@example.net', role_names: dummy_role.name }
        humanized_changes << I18n.t("audit_log.agent.description_audit_enhanced.creation_with_role", **agent_info)
        humanized_changes << I18n.t("audit_log.agent.description_audit_enhanced.company_create",  company: new_department.to_a.join(", ") )
        expect(transformed.second).to eq(humanized_changes.second)
      end
    end

    it "transforms 'department_names' create with empty department" do
      new_department = []
      associated_object = { role_id: dummy_role.id, role_name: dummy_role.name, department_names: new_department }
      hypertrail_response = mock_agent_response(agents_proxy, 'create', { associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to eq(1)
        humanized_changes = []
        agent_info = agents_proxy.values.first
        agent_type = (agent_info[:occasional] ? I18n.t('agent.occasional') : I18n.t('agent.full_time'))
        user = @account.users.find_by(id: agent_info.user_id)
        agent_info = { agent_name: user.name, agent_type: agent_type.downcase, agent_email: user.email, role_names: dummy_role.name }
        humanized_changes << I18n.t("audit_log.agent.description_audit_enhanced.creation_with_role", **agent_info)
        humanized_changes << I18n.t("audit_log.agent.description_audit_enhanced.department_create",  department: new_department.to_a.join(", ") ) if new_department.present?
        expect(transformed.first.first).to eq(humanized_changes.first)
      end
    end

    it "transforms 'can_see_all_tickets_from_associated_departments' create" do
      new_can_see_all_tickets_from_associated_departments = true
      associated_object = { role_id: dummy_role.id, role_name: dummy_role.name, can_see_all_tickets_from_associated_departments: new_can_see_all_tickets_from_associated_departments }
      hypertrail_response = mock_agent_response(agents_proxy, 'create', { associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to eq(2)
        humanized_changes = []
        agent_info = { agent_name: 'dummy_name', agent_type: I18n.t('agent.full_time').downcase, agent_email: 'dummy123@example.net', role_names: dummy_role.name }
        humanized_changes << I18n.t("audit_log.agent.description_audit_enhanced.creation_with_role", **agent_info)
        humanized_changes << I18n.t("audit_log.agent.description_audit_enhanced.can_see_tickets_assc_dept_create",  status: new_can_see_all_tickets_from_associated_departments ? I18n.t("itil.probe.yes_btn") : I18n.t("itil.probe.no_btn") )
        expect(transformed.second).to eq(humanized_changes.second)
      end
    end

    it "transforms 'can_see_all_tickets_from_associated_departments' create" do
      new_can_see_all_tickets_from_associated_departments = false
      associated_object = { role_id: dummy_role.id, role_name: dummy_role.name, can_see_all_tickets_from_associated_departments: new_can_see_all_tickets_from_associated_departments }
      hypertrail_response = mock_agent_response(agents_proxy, 'create', { associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to eq(2)
        humanized_changes = []
        agent_info = { agent_name: 'dummy_name', agent_type: I18n.t('agent.full_time').downcase, agent_email: 'dummy123@example.net', role_names: dummy_role.name }
        humanized_changes << I18n.t("audit_log.agent.description_audit_enhanced.creation_with_role", **agent_info)
        humanized_changes << I18n.t("audit_log.agent.description_audit_enhanced.can_see_tickets_assc_dept_create",  status: new_can_see_all_tickets_from_associated_departments ? I18n.t("itil.probe.yes_btn") : I18n.t("itil.probe.no_btn") )
        expect(transformed.second).to eq(humanized_changes.second)
      end
    end

    it "transforms 'reporting_manager' create" do
      new_reporting_manager = {user: { name: "test 2" } }
      associated_object = { role_id: dummy_role.id, role_name: dummy_role.name, reporting_manager: new_reporting_manager }
      hypertrail_response = mock_agent_response(agents_proxy, 'create', { associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to eq(2)
        humanized_changes = []
        agent_info = { agent_name: 'dummy_name', agent_type: I18n.t('agent.full_time').downcase, agent_email: 'dummy123@example.net', role_names: dummy_role.name }
        humanized_changes << I18n.t("audit_log.agent.description_audit_enhanced.creation_with_role", **agent_info)
        humanized_changes << I18n.t("audit_log.agent.description_audit_enhanced.reporting_manager_create",  manager_name: new_reporting_manager[:user][:name] )
        expect(transformed.second).to eq(humanized_changes.second)
      end
    end

    it "transforms 'address' create" do
      new_address = Faker::Address.street_address
      associated_object = { role_id: dummy_role.id, role_name: dummy_role.name, address: new_address }
      hypertrail_response = mock_agent_response(agents_proxy, 'create', { associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to eq(2)
        humanized_changes = []
        agent_info = { agent_name: 'dummy_name', agent_type: I18n.t('agent.full_time').downcase, agent_email: 'dummy123@example.net', role_names: dummy_role.name }
        humanized_changes << I18n.t("audit_log.agent.description_audit_enhanced.creation_with_role", **agent_info)
        old_address = I18n.t("activities.none")
        humanized_changes << I18n.t("audit_log.agent.description_audit_enhanced.address_update",  from_addr: old_address, to_addr: new_address )
        expect(transformed.second).to eq(humanized_changes.second)
      end
    end

    it "transforms 'description' create" do
      new_description = Faker::Lorem.characters(number: 20)
      associated_object = { role_id: dummy_role.id, role_name: dummy_role.name, description: new_description }
      hypertrail_response = mock_agent_response(agents_proxy, 'create', { associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to eq(2)
        humanized_changes = []
        agent_info = { agent_name: 'dummy_name', agent_type: I18n.t('agent.full_time').downcase, agent_email: 'dummy123@example.net', role_names: dummy_role.name }
        humanized_changes << I18n.t("audit_log.agent.description_audit_enhanced.creation_with_role", **agent_info)
        old_description = I18n.t("activities.none")
        humanized_changes << I18n.t("audit_log.agent.description_audit_enhanced.background_info_update",  old_info: old_description, new_info: new_description )
        expect(transformed.second).to eq(humanized_changes.second)
      end
    end

    it "transforms 'custom_field text' create" do
      new_custom_field = get_custom_fields_hash[:custom_fields][0]
      associated_object = { role_id: dummy_role.id, role_name: dummy_role.name, scoreboard_level: nil, custom_fields: [new_custom_field] }
      hypertrail_response = mock_agent_response(agents_proxy, 'create', { associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to eq(2)
        humanized_changes = []
        agent_info = { agent_name: 'dummy_name', agent_type: I18n.t('agent.full_time').downcase, agent_email: 'dummy123@example.net', role_names: dummy_role.name }
        humanized_changes << I18n.t("audit_log.agent.description_audit_enhanced.creation_with_role", **agent_info)
        value = new_custom_field[:value]
        if value.nil?
          value = I18n.t("activities.none")
        elsif new_custom_field[:type] == "date"
          value = DateTime.parse(value.to_s).strftime('%d %b, %Y')
        elsif new_custom_field[:type] == "checkbox"
          value = value ? I18n.t("itil.probe.yes_btn") : I18n.t("itil.probe.no_btn")
        end
        humanized_changes << I18n.t("audit_log.agent.description_audit_enhanced.custom_field_set", **{
          field_name: new_custom_field[:label],
          value: value
        }) unless new_custom_field[:value].nil?
        expect(transformed.second).to eq(humanized_changes.second)
      end
    end

    it "transforms 'custom_field text' create" do
      new_custom_field = get_custom_fields_hash[:custom_fields][0]
      new_custom_field[:value] = nil
      associated_object = { role_id: dummy_role.id, role_name: dummy_role.name, scoreboard_level: nil, custom_fields: [new_custom_field] }
      hypertrail_response = mock_agent_response(agents_proxy, 'create', { associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to eq(1)
        humanized_changes = []
        agent_info = { agent_name: 'dummy_name', agent_type: I18n.t('agent.full_time').downcase, agent_email: 'dummy123@example.net', role_names: dummy_role.name }
        humanized_changes << I18n.t("audit_log.agent.description_audit_enhanced.creation_with_role", **agent_info)
        value = new_custom_field[:value]
        if value.nil?
          value = I18n.t("activities.none")
        elsif new_custom_field[:type] == "date"
          value = DateTime.parse(value.to_s).strftime('%d %b, %Y')
        elsif new_custom_field[:type] == "checkbox"
          value = value ? I18n.t("itil.probe.yes_btn") : I18n.t("itil.probe.no_btn")
        end
        humanized_changes << I18n.t("audit_log.agent.description_audit_enhanced.custom_field_set", **{
          field_name: new_custom_field[:label],
          value: value
        }) unless new_custom_field[:value].nil?
        expect(transformed.size).to eq(humanized_changes.size)
      end
    end

    it "transforms 'custom_field text' create" do
      new_custom_field = get_custom_fields_hash[:custom_fields][0]
      allow_any_instance_of(User).to receive_message_chain(:non_viewable_contact_fields, :map).and_return([new_custom_field[:name]])
      associated_object = { role_id: dummy_role.id, role_name: dummy_role.name, scoreboard_level: nil, custom_fields: [new_custom_field] }
      hypertrail_response = mock_agent_response(agents_proxy, 'create', { associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.last).to eq(I18n.t("audit_log.agent.description_audit_enhanced.restricted_field_set",  field_name: new_custom_field[:label]))
      end
    end

    it "transforms 'custom_field paragraph' create" do
      new_custom_field = get_custom_fields_hash[:custom_fields][1]
      associated_object = { role_id: dummy_role.id, role_name: dummy_role.name, scoreboard_level: nil, custom_fields: [new_custom_field] }
      hypertrail_response = mock_agent_response(agents_proxy, 'create', { associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to eq(2)
        humanized_changes = []
        agent_info = { agent_name: 'dummy_name', agent_type: I18n.t('agent.full_time').downcase, agent_email: 'dummy123@example.net', role_names: dummy_role.name }
        humanized_changes << I18n.t("audit_log.agent.description_audit_enhanced.creation_with_role", **agent_info)
        value = new_custom_field[:value]
        if value.nil?
          value = I18n.t("activities.none")
        elsif new_custom_field[:type] == "date"
          value = DateTime.parse(value.to_s).strftime('%d %b, %Y')
        elsif new_custom_field[:type] == "checkbox"
          value = value ? I18n.t("itil.probe.yes_btn") : I18n.t("itil.probe.no_btn")
        end
        humanized_changes << I18n.t("audit_log.agent.description_audit_enhanced.custom_field_set", **{
          field_name: new_custom_field[:label],
          value: value
        }) unless new_custom_field[:value].nil?
        expect(transformed.second).to eq(humanized_changes.second)
      end
    end

    it "transforms 'custom_field paragraph' create" do
      new_custom_field = get_custom_fields_hash[:custom_fields][1]
      new_custom_field[:value] = nil
      associated_object = { role_id: dummy_role.id, role_name: dummy_role.name, scoreboard_level: nil, custom_fields: [new_custom_field] }
      hypertrail_response = mock_agent_response(agents_proxy, 'create', { associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to eq(1)
        humanized_changes = []
        agent_info = { agent_name: 'dummy_name', agent_type: I18n.t('agent.full_time').downcase, agent_email: 'dummy123@example.net', role_names: dummy_role.name }
        humanized_changes << I18n.t("audit_log.agent.description_audit_enhanced.creation_with_role", **agent_info)
        value = new_custom_field[:value]
        if value.nil?
          value = I18n.t("activities.none")
        elsif new_custom_field[:type] == "date"
          value = DateTime.parse(value.to_s).strftime('%d %b, %Y')
        elsif new_custom_field[:type] == "checkbox"
          value = value ? I18n.t("itil.probe.yes_btn") : I18n.t("itil.probe.no_btn")
        end
        humanized_changes << I18n.t("audit_log.agent.description_audit_enhanced.custom_field_set", **{
          field_name: new_custom_field[:label],
          value: value
        }) unless new_custom_field[:value].nil?
        expect(transformed.size).to eq(humanized_changes.size)
      end
    end

    it "transforms 'custom_field checkbox' create" do
      new_custom_field = get_custom_fields_hash[:custom_fields][2]
      associated_object = { role_id: dummy_role.id, role_name: dummy_role.name, scoreboard_level: nil, custom_fields: [new_custom_field] }
      hypertrail_response = mock_agent_response(agents_proxy, 'create', { associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to eq(2)
        humanized_changes = []
        agent_info = { agent_name: 'dummy_name', agent_type: I18n.t('agent.full_time').downcase, agent_email: 'dummy123@example.net', role_names: dummy_role.name }
        humanized_changes << I18n.t("audit_log.agent.description_audit_enhanced.creation_with_role", **agent_info)
        value = new_custom_field[:value]
        if value.nil?
          value = I18n.t("activities.none")
        elsif new_custom_field[:type] == "date"
          value = DateTime.parse(value.to_s).strftime('%d %b, %Y')
        elsif new_custom_field[:type] == "checkbox"
          value = value ? I18n.t("itil.probe.yes_btn") : I18n.t("itil.probe.no_btn")
        end
        humanized_changes << I18n.t("audit_log.agent.description_audit_enhanced.custom_field_set", **{
          field_name: new_custom_field[:label],
          value: value
        }) unless new_custom_field[:value].nil?
        expect(transformed.second).to eq(humanized_changes.second)
      end
    end

    it "transforms 'custom_field checkbox' create" do
      new_custom_field = get_custom_fields_hash[:custom_fields][2]
      new_custom_field[:value] = false
      associated_object = { role_id: dummy_role.id, role_name: dummy_role.name, scoreboard_level: nil, custom_fields: [new_custom_field] }
      hypertrail_response = mock_agent_response(agents_proxy, 'create', { associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to eq(2)
        humanized_changes = []
        agent_info = { agent_name: 'dummy_name', agent_type: I18n.t('agent.full_time').downcase, agent_email: 'dummy123@example.net', role_names: dummy_role.name }
        humanized_changes << I18n.t("audit_log.agent.description_audit_enhanced.creation_with_role", **agent_info)
        value = new_custom_field[:value]
        if value.nil?
          value = I18n.t("activities.none")
        elsif new_custom_field[:type] == "date"
          value = DateTime.parse(value.to_s).strftime('%d %b, %Y')
        elsif new_custom_field[:type] == "checkbox"
          value = value ? I18n.t("itil.probe.yes_btn") : I18n.t("itil.probe.no_btn")
        end
        humanized_changes << I18n.t("audit_log.agent.description_audit_enhanced.custom_field_set", **{
          field_name: new_custom_field[:label],
          value: value
        }) unless new_custom_field[:value].nil?
        expect(transformed.second).to eq(humanized_changes.second)
      end
    end

    it "transforms 'custom_field checkbox' create" do
      new_custom_field = get_custom_fields_hash[:custom_fields][2]
      new_custom_field[:value] = nil
      associated_object = { role_id: dummy_role.id, role_name: dummy_role.name, scoreboard_level: nil, custom_fields: [new_custom_field] }
      hypertrail_response = mock_agent_response(agents_proxy, 'create', { associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to eq(1)
        humanized_changes = []
        agent_info = { agent_name: 'dummy_name', agent_type: I18n.t('agent.full_time').downcase, agent_email: 'dummy123@example.net', role_names: dummy_role.name }
        humanized_changes << I18n.t("audit_log.agent.description_audit_enhanced.creation_with_role", **agent_info)
        value = new_custom_field[:value]
        if value.nil?
          value = I18n.t("activities.none")
        elsif new_custom_field[:type] == "date"
          value = DateTime.parse(value.to_s).strftime('%d %b, %Y')
        elsif new_custom_field[:type] == "checkbox"
          value = value ? I18n.t("itil.probe.yes_btn") : I18n.t("itil.probe.no_btn")
        end
        humanized_changes << I18n.t("audit_log.agent.description_audit_enhanced.custom_field_set", **{
          field_name: new_custom_field[:label],
          value: value
        }) unless new_custom_field[:value].nil?
        expect(transformed.size).to eq(humanized_changes.size)
      end
    end

    it "transforms 'custom_field number' create" do
      new_custom_field = get_custom_fields_hash[:custom_fields][3]
      associated_object = { role_id: dummy_role.id, role_name: dummy_role.name, scoreboard_level: nil, custom_fields: [new_custom_field] }
      hypertrail_response = mock_agent_response(agents_proxy, 'create', { associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to eq(2)
        humanized_changes = []
        agent_info = { agent_name: 'dummy_name', agent_type: I18n.t('agent.full_time').downcase, agent_email: 'dummy123@example.net', role_names: dummy_role.name }
        humanized_changes << I18n.t("audit_log.agent.description_audit_enhanced.creation_with_role", **agent_info)
        value = new_custom_field[:value]
        if value.nil?
          value = I18n.t("activities.none")
        elsif new_custom_field[:type] == "date"
          value = DateTime.parse(value.to_s).strftime('%d %b, %Y')
        elsif new_custom_field[:type] == "checkbox"
          value = value ? I18n.t("itil.probe.yes_btn") : I18n.t("itil.probe.no_btn")
        end
        humanized_changes << I18n.t("audit_log.agent.description_audit_enhanced.custom_field_set", **{
          field_name: new_custom_field[:label],
          value: value
        }) unless new_custom_field[:value].nil?
        expect(transformed.second).to eq(humanized_changes.second)
      end
    end

    it "transforms 'custom_field number' create" do
      new_custom_field = get_custom_fields_hash[:custom_fields][3]
      new_custom_field[:value] = nil
      associated_object = { role_id: dummy_role.id, role_name: dummy_role.name, scoreboard_level: nil, custom_fields: [new_custom_field] }
      hypertrail_response = mock_agent_response(agents_proxy, 'create', { associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to eq(1)
        humanized_changes = []
        agent_info = { agent_name: 'dummy_name', agent_type: I18n.t('agent.full_time').downcase, agent_email: 'dummy123@example.net', role_names: dummy_role.name }
        humanized_changes << I18n.t("audit_log.agent.description_audit_enhanced.creation_with_role", **agent_info)
        value = new_custom_field[:value]
        if value.nil?
          value = I18n.t("activities.none")
        elsif new_custom_field[:type] == "date"
          value = DateTime.parse(value.to_s).strftime('%d %b, %Y')
        elsif new_custom_field[:type] == "checkbox"
          value = value ? I18n.t("itil.probe.yes_btn") : I18n.t("itil.probe.no_btn")
        end
        humanized_changes << I18n.t("audit_log.agent.description_audit_enhanced.custom_field_set", **{
          field_name: new_custom_field[:label],
          value: value
        }) unless new_custom_field[:value].nil?
        expect(transformed.size).to eq(humanized_changes.size)
      end
    end

    it "transforms 'custom_field dropdown' create" do
      new_custom_field = get_custom_fields_hash[:custom_fields][4]
      associated_object = { role_id: dummy_role.id, role_name: dummy_role.name, scoreboard_level: nil, custom_fields: [new_custom_field] }
      hypertrail_response = mock_agent_response(agents_proxy, 'create', { associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to eq(2)
        humanized_changes = []
        agent_info = { agent_name: 'dummy_name', agent_type: I18n.t('agent.full_time').downcase, agent_email: 'dummy123@example.net', role_names: dummy_role.name }
        humanized_changes << I18n.t("audit_log.agent.description_audit_enhanced.creation_with_role", **agent_info)
        value = new_custom_field[:value]
        if value.nil?
          value = I18n.t("activities.none")
        elsif new_custom_field[:type] == "date"
          value = DateTime.parse(value.to_s).strftime('%d %b, %Y')
        elsif new_custom_field[:type] == "checkbox"
          value = value ? I18n.t("itil.probe.yes_btn") : I18n.t("itil.probe.no_btn")
        end
        humanized_changes << I18n.t("audit_log.agent.description_audit_enhanced.custom_field_set", **{
          field_name: new_custom_field[:label],
          value: value
        }) unless new_custom_field[:value].nil?
        expect(transformed.second).to eq(humanized_changes.second)
      end
    end

    it "transforms 'custom_field dropdown' create" do
      new_custom_field = get_custom_fields_hash[:custom_fields][4]
      new_custom_field[:value] = nil
      associated_object = { role_id: dummy_role.id, role_name: dummy_role.name, scoreboard_level: nil, custom_fields: [new_custom_field] }
      hypertrail_response = mock_agent_response(agents_proxy, 'create', { associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to eq(1)
        humanized_changes = []
        agent_info = { agent_name: 'dummy_name', agent_type: I18n.t('agent.full_time').downcase, agent_email: 'dummy123@example.net', role_names: dummy_role.name }
        humanized_changes << I18n.t("audit_log.agent.description_audit_enhanced.creation_with_role", **agent_info)
        value = new_custom_field[:value]
        if value.nil?
          value = I18n.t("activities.none")
        elsif new_custom_field[:type] == "date"
          value = DateTime.parse(value.to_s).strftime('%d %b, %Y')
        elsif new_custom_field[:type] == "checkbox"
          value = value ? I18n.t("itil.probe.yes_btn") : I18n.t("itil.probe.no_btn")
        end
        humanized_changes << I18n.t("audit_log.agent.description_audit_enhanced.custom_field_set", **{
          field_name: new_custom_field[:label],
          value: value
        }) unless new_custom_field[:value].nil?
        expect(transformed.size).to eq(humanized_changes.size)
      end
    end

    it "transforms 'custom_field date' create" do
      new_custom_field = get_custom_fields_hash[:custom_fields][5]
      associated_object = { role_id: dummy_role.id, role_name: dummy_role.name, scoreboard_level: nil, custom_fields: [new_custom_field] }
      hypertrail_response = mock_agent_response(agents_proxy, 'create', { associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to eq(2)
        humanized_changes = []
        agent_info = { agent_name: 'dummy_name', agent_type: I18n.t('agent.full_time').downcase, agent_email: 'dummy123@example.net', role_names: dummy_role.name }
        humanized_changes << I18n.t("audit_log.agent.description_audit_enhanced.creation_with_role", **agent_info)
        value = new_custom_field[:value]
        if value.nil?
          value = I18n.t("activities.none")
        elsif new_custom_field[:type] == "date"
          value = DateTime.parse(value.to_s).strftime('%d %b, %Y')
        elsif new_custom_field[:type] == "checkbox"
          value = value ? I18n.t("itil.probe.yes_btn") : I18n.t("itil.probe.no_btn")
        end
        humanized_changes << I18n.t("audit_log.agent.description_audit_enhanced.custom_field_set", **{
          field_name: new_custom_field[:label],
          value: value
        }) unless new_custom_field[:value].nil?
        expect(transformed.second).to eq(humanized_changes.second)
      end
    end

    it "transforms 'custom_field date' create" do
      new_custom_field = get_custom_fields_hash[:custom_fields][5]
      new_custom_field[:value] = nil
      associated_object = { role_id: dummy_role.id, role_name: dummy_role.name, scoreboard_level: nil, custom_fields: [new_custom_field] }
      hypertrail_response = mock_agent_response(agents_proxy, 'create', { associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to eq(1)
        humanized_changes = []
        agent_info = { agent_name: 'dummy_name', agent_type: I18n.t('agent.full_time').downcase, agent_email: 'dummy123@example.net', role_names: dummy_role.name }
        humanized_changes << I18n.t("audit_log.agent.description_audit_enhanced.creation_with_role", **agent_info)
        value = new_custom_field[:value]
        if value.nil?
          value = I18n.t("activities.none")
        elsif new_custom_field[:type] == "date"
          value = DateTime.parse(value.to_s).strftime('%d %b, %Y')
        elsif new_custom_field[:type] == "checkbox"
          value = value ? I18n.t("itil.probe.yes_btn") : I18n.t("itil.probe.no_btn")
        end
        humanized_changes << I18n.t("audit_log.agent.description_audit_enhanced.custom_field_set", **{
          field_name: new_custom_field[:label],
          value: value
        }) unless new_custom_field[:value].nil?
        expect(transformed.size).to eq(humanized_changes.size)
      end
    end

    it "transforms 'custom_field phone_number' create" do
      new_custom_field = get_custom_fields_hash[:custom_fields][6]
      associated_object = { role_id: dummy_role.id, role_name: dummy_role.name, scoreboard_level: nil, custom_fields: [new_custom_field] }
      hypertrail_response = mock_agent_response(agents_proxy, 'create', { associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to eq(2)
        humanized_changes = []
        agent_info = { agent_name: 'dummy_name', agent_type: I18n.t('agent.full_time').downcase, agent_email: 'dummy123@example.net', role_names: dummy_role.name }
        humanized_changes << I18n.t("audit_log.agent.description_audit_enhanced.creation_with_role", **agent_info)
        value = new_custom_field[:value]
        if value.nil?
          value = I18n.t("activities.none")
        elsif new_custom_field[:type] == "date"
          value = DateTime.parse(value.to_s).strftime('%d %b, %Y')
        elsif new_custom_field[:type] == "checkbox"
          value = value ? I18n.t("itil.probe.yes_btn") : I18n.t("itil.probe.no_btn")
        end
        humanized_changes << I18n.t("audit_log.agent.description_audit_enhanced.custom_field_set", **{
          field_name: new_custom_field[:label],
          value: value
        }) unless new_custom_field[:value].nil?
        expect(transformed.second).to eq(humanized_changes.second)
      end
    end

    it "transforms 'custom_field phone_number' create" do
      new_custom_field = get_custom_fields_hash[:custom_fields][6]
      new_custom_field[:value] = nil
      associated_object = { role_id: dummy_role.id, role_name: dummy_role.name, scoreboard_level: nil, custom_fields: [new_custom_field] }
      hypertrail_response = mock_agent_response(agents_proxy, 'create', { associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to eq(1)
        humanized_changes = []
        agent_info = { agent_name: 'dummy_name', agent_type: I18n.t('agent.full_time').downcase, agent_email: 'dummy123@example.net', role_names: dummy_role.name }
        humanized_changes << I18n.t("audit_log.agent.description_audit_enhanced.creation_with_role", **agent_info)
        value = new_custom_field[:value]
        if value.nil?
          value = I18n.t("activities.none")
        elsif new_custom_field[:type] == "date"
          value = DateTime.parse(value.to_s).strftime('%d %b, %Y')
        elsif new_custom_field[:type] == "checkbox"
          value = value ? I18n.t("itil.probe.yes_btn") : I18n.t("itil.probe.no_btn")
        end
        humanized_changes << I18n.t("audit_log.agent.description_audit_enhanced.custom_field_set", **{
          field_name: new_custom_field[:label],
          value: value
        }) unless new_custom_field[:value].nil?
        expect(transformed.size).to eq(humanized_changes.size)
      end
    end

    it "transforms 'custom_field url' create" do
      new_custom_field = get_custom_fields_hash[:custom_fields][7]
      associated_object = { role_id: dummy_role.id, role_name: dummy_role.name, scoreboard_level: nil, custom_fields: [new_custom_field] }
      hypertrail_response = mock_agent_response(agents_proxy, 'create', { associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to eq(2)
        humanized_changes = []
        agent_info = { agent_name: 'dummy_name', agent_type: I18n.t('agent.full_time').downcase, agent_email: 'dummy123@example.net', role_names: dummy_role.name }
        humanized_changes << I18n.t("audit_log.agent.description_audit_enhanced.creation_with_role", **agent_info)
        value = new_custom_field[:value]
        if value.nil?
          value = I18n.t("activities.none")
        elsif new_custom_field[:type] == "date"
          value = DateTime.parse(value.to_s).strftime('%d %b, %Y')
        elsif new_custom_field[:type] == "checkbox"
          value = value ? I18n.t("itil.probe.yes_btn") : I18n.t("itil.probe.no_btn")
        end
        humanized_changes << I18n.t("audit_log.agent.description_audit_enhanced.custom_field_set", **{
          field_name: new_custom_field[:label],
          value: value
        }) unless new_custom_field[:value].nil?
        expect(transformed.second).to eq(humanized_changes.second)
      end
    end

    it "transforms 'custom_field url' create" do
      new_custom_field = get_custom_fields_hash[:custom_fields][7]
      new_custom_field[:value] = nil
      associated_object = { role_id: dummy_role.id, role_name: dummy_role.name, scoreboard_level: nil, custom_fields: [new_custom_field] }
      hypertrail_response = mock_agent_response(agents_proxy, 'create', { associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to eq(1)
        humanized_changes = []
        agent_info = { agent_name: 'dummy_name', agent_type: I18n.t('agent.full_time').downcase, agent_email: 'dummy123@example.net', role_names: dummy_role.name }
        humanized_changes << I18n.t("audit_log.agent.description_audit_enhanced.creation_with_role", **agent_info)
        value = new_custom_field[:value]
        if value.nil?
          value = I18n.t("activities.none")
        elsif new_custom_field[:type] == "date"
          value = DateTime.parse(value.to_s).strftime('%d %b, %Y')
        elsif new_custom_field[:type] == "checkbox"
          value = value ? I18n.t("itil.probe.yes_btn") : I18n.t("itil.probe.no_btn")
        end
        humanized_changes << I18n.t("audit_log.agent.description_audit_enhanced.custom_field_set", **{
          field_name: new_custom_field[:label],
          value: value
        }) unless new_custom_field[:value].nil?
        expect(transformed.size).to eq(humanized_changes.size)
      end
    end

    it "transforms deletion" do
      hypertrail_response = mock_agent_response(agents_proxy, 'delete')
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        user_id = agents_proxy.values.first.user_id
        user = @account.users.find_by(id: user_id)
        expect(transformed.first).to eq(I18n.t("audit_log.agent.description_audit_enhanced.deletion",  agent_name: user.name, agent_email: user.email ))
      end
    end

    context 'name change' do

      it "transforms 'first name nil' change" do
        new_first_name = Faker::Name.first_name
        new_last_name = Faker::Name.last_name
        hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'name_change_with_old_first_name_nil', associated_object: {first_name: new_first_name, last_name: new_last_name} })
        name_value = hypertrail_response[:data][0][:content][:changes][:first_name]
        hypertrail_response[:data][0][:content][:changes][:name] = [name_value[0], name_value[1]]
        hypertrail_response[:data].map do |entry|
          transformed = klass.new(entry).transform[:changes]
          expect(transformed.size).to be(4)
          user_id = agents_proxy.values.first.user_id
          old_name = @account.users.find_by(id: user_id).last_name
          expect(transformed.fourth).to eq(I18n.t("audit_log.agent.description_audit_enhanced.name_update",  agent_old_name: old_name, agent_new_name: new_first_name + ' ' + new_last_name))
        end
      end

      it "transforms 'name' change" do
        new_first_name = Faker::Name.first_name
        new_last_name = Faker::Name.last_name
        hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'name_change', associated_object: {first_name: new_first_name, last_name: new_last_name} })
        name_value = hypertrail_response[:data][0][:content][:changes][:first_name]
        hypertrail_response[:data][0][:content][:changes][:name] = [name_value[0], name_value[1]]
        hypertrail_response[:data].map do |entry|
          transformed = klass.new(entry).transform[:changes]
          expect(transformed.size).to be(4)
          user_id = agents_proxy.values.first.user_id
          old_name = @account.users.find_by(id: user_id).first_name + ' ' + @account.users.find_by(id: user_id).last_name
          expect(transformed.fourth).to eq(I18n.t("audit_log.agent.description_audit_enhanced.name_update",  agent_old_name: old_name, agent_new_name: new_first_name + ' ' + new_last_name))
        end
      end

      it "transforms 'last name nil' change" do
        new_first_name = Faker::Name.first_name
        new_last_name = Faker::Name.last_name
        hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'name_change_with_old_last_name_nil', associated_object: {first_name: new_first_name, last_name: new_last_name} })
        name_value = hypertrail_response[:data][0][:content][:changes][:first_name]
        hypertrail_response[:data][0][:content][:changes][:name] = [name_value[0], name_value[1]]
        hypertrail_response[:data].map do |entry|
          transformed = klass.new(entry).transform[:changes]
          expect(transformed.size).to be(4)
          user_id = agents_proxy.values.first.user_id
          old_name = @account.users.find_by(id: user_id).first_name
          expect(transformed.fourth).to eq(I18n.t('audit_log.agent.description_audit_enhanced.name_update',  agent_old_name: old_name, agent_new_name: new_first_name + ' ' + new_last_name))
        end
      end

      it "transforms 'both old name nil' change" do
        new_first_name = Faker::Name.first_name
        new_last_name = Faker::Name.last_name
        hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'name_change_with_old_name_nil', associated_object: {first_name: new_first_name, last_name: new_last_name} })
        name_value = hypertrail_response[:data][0][:content][:changes][:first_name]
        hypertrail_response[:data][0][:content][:changes][:name] = [name_value[0], name_value[1]]
        hypertrail_response[:data].map do |entry|
          transformed = klass.new(entry).transform[:changes]
          expect(transformed.size).to be(4)
          expect(transformed.fourth).to eq(I18n.t('audit_log.agent.description_audit_enhanced.name_update',  agent_old_name: I18n.t("activities.none"), agent_new_name: new_first_name + ' ' + new_last_name))
        end
      end

      it "transforms 'first name change is nil'" do
        new_first_name = Faker::Name.first_name
        new_last_name = Faker::Name.last_name
        hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'first_name_change_nil', associated_object: {first_name: new_first_name, last_name: new_last_name} })
        name_value = hypertrail_response[:data][0][:content][:changes][:last_name]
        hypertrail_response[:data][0][:content][:changes][:name] = [name_value[0], name_value[1]]
        hypertrail_response[:data].map do |entry|
          transformed = klass.new(entry).transform[:changes]
          expect(transformed.size).to be(1)
        end
      end

      it "transforms 'last name change is nil'" do
        new_first_name = Faker::Name.first_name
        new_last_name = Faker::Name.last_name
        hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'last_name_change_nil', associated_object: {first_name: new_first_name, last_name: new_last_name} })
        name_value = hypertrail_response[:data][0][:content][:changes][:first_name]
        hypertrail_response[:data][0][:content][:changes][:name] = [name_value[0], name_value[1]]
        hypertrail_response[:data].map do |entry|
          transformed = klass.new(entry).transform[:changes]
          expect(transformed.size).to be(1)
        end
      end
    end

    it "transforms 'occasional' change" do
      occasional = true
      hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'occasional_change', associated_object: {occasional: occasional} })
      hypertrail_response[:data].first[:content][:properties].merge!(occasional: true)
      hypertrail_response[:data].first[:actor].merge!(name: "system")
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        agent_info = agents_proxy.values.first
        user = @account.users.find_by(id: agent_info.user_id)
        user_performed = hypertrail_response[:data].first[:actor][:name]
        expect(transformed.first).to eq(I18n.t("audit_log.agent.description_audit_enhanced.occasional",  user_performed: user_performed, changed_user: user.name))
      end
    end

    it "transforms 'first_name' change" do
      new_first_name = Faker::Name.name
      hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'first_name_change', associated_object: {first_name: new_first_name} })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        user_id = agents_proxy.values.first.user_id
        old_first_name = @account.users.find_by(id: user_id).first_name
        expect(transformed.first).to eq(I18n.t("audit_log.agent.description_audit_enhanced.first_name_update", agent_old_first_name: old_first_name, agent_new_first_name: new_first_name))
      end
    end

    it "transforms 'last_name' change" do
      new_last_name = Faker::Name.name
      hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'last_name_change', associated_object: {last_name: new_last_name}})
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        user_id = agents_proxy.values.first.user_id
        old_last_name = @account.users.find_by(id: user_id).last_name
        expect(transformed.first).to eq(I18n.t("audit_log.agent.description_audit_enhanced.last_name_update", agent_old_last_name: old_last_name, agent_new_last_name: new_last_name))
      end
    end

    it "transforms 'job_title' change" do
      new_title = Faker::Name.prefix
      hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'title_update', associated_object: {job_title: new_title}})
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to eq(1)
        user_id = agents_proxy.values.first.user_id
        old_title = @account.users.find_by(id: user_id).job_title
        expect(transformed.first).to eq(I18n.t("audit_log.agent.description_audit_enhanced.title_update", old_title: old_title, new_title: new_title))
      end
    end
    it "transforms 'job_title' change" do
      new_title = nil
      hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'title_update', associated_object: {job_title: new_title}})
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to eq(1)
        user_id = agents_proxy.values.first.user_id
        old_title = @account.users.find_by(id: user_id).job_title
        expect(transformed.first).to eq(I18n.t("audit_log.agent.description_audit_enhanced.title_update", old_title: old_title, new_title: I18n.t("activities.none")))
      end
    end
    it "transforms 'job_title' change" do
      new_title = Faker::Name.prefix
      hypertrail_response = mock_enhanced_agent_response(agents_enhanced_proxy, 'update', { update: 'title_update', associated_object: {job_title: new_title}})
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to eq(1)
        old_title = I18n.t("activities.none")
        expect(transformed.first).to eq(I18n.t("audit_log.agent.description_audit_enhanced.title_update", old_title: old_title, new_title: new_title))
      end
    end

    it "transforms 'phone' change" do
      new_phone_no = Faker::PhoneNumber.phone_number
      hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'work_phone_update', associated_object: {phone: new_phone_no}})
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to eq(1)
        user_id = agents_proxy.values.first.user_id
        old_phone_no = @account.users.find_by(id: user_id).phone
        expect(transformed.first).to eq(I18n.t("audit_log.agent.description_audit_enhanced.work_phone_update", old_phone_no: old_phone_no, new_phone_no: new_phone_no))
      end
    end
    it "transforms 'phone' change" do
      new_phone_no = nil
      hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'work_phone_update', associated_object: {phone: new_phone_no}})
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to eq(1)
        user_id = agents_proxy.values.first.user_id
        old_phone_no = @account.users.find_by(id: user_id).phone
        expect(transformed.first).to eq(I18n.t("audit_log.agent.description_audit_enhanced.work_phone_update", old_phone_no: old_phone_no, new_phone_no: I18n.t("activities.none")))
      end
    end
    it "transforms 'phone' change" do
      new_phone_no = Faker::PhoneNumber.phone_number
      hypertrail_response = mock_enhanced_agent_response(agents_enhanced_proxy, 'update', { update: 'work_phone_update', associated_object: {phone: new_phone_no}})
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to eq(1)
        old_phone_no = I18n.t("activities.none")
        expect(transformed.first).to eq(I18n.t("audit_log.agent.description_audit_enhanced.work_phone_update", old_phone_no: old_phone_no, new_phone_no: new_phone_no))
      end
    end

    it "transforms 'department' change" do
      hypertrail_response = mock_enhanced_agent_response(agents_enhanced_proxy, 'update', { update: 'department_change' })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to eq(3)
        expect(transformed.second).to eq("Associated with department <strong>Strategy, Planning, & Learning</strong>")
        expect(transformed.third).to eq("Disassociated from department <strong>HR</strong>")
      end
    end

    it "transforms 'department' add" do
      hypertrail_response = mock_enhanced_agent_response(agents_enhanced_proxy, 'update', { update: 'department_add' })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to eq(1)
        expect(transformed.first).to eq("Associated with department <strong>Finance</strong>")
      end
    end

    it "transforms 'no_department' add" do
      hypertrail_response = mock_enhanced_agent_response(agents_enhanced_proxy, 'update', { update: 'no_department' })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform&.dig(:changes)
        expect(transformed).to eq(nil)
      end
    end

    it "transforms 'department' remove" do
      hypertrail_response = mock_enhanced_agent_response(agents_enhanced_proxy, 'update', { update: 'department_remove' })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to eq(1)
        expect(transformed.first).to eq("Disassociated from department <strong>HR</strong>")
      end
    end

    it "transforms 'company' change" do
      allow_any_instance_of(Account).to receive(:msp_enabled?).and_return(true)
      hypertrail_response = mock_enhanced_agent_response(agents_enhanced_proxy, 'update', { update: 'department_change' })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to eq(3)
        expect(transformed.second).to eq("Associated with company <strong>Strategy, Planning, & Learning</strong>")
        expect(transformed.third).to eq("Disassociated from company <strong>HR</strong>")
      end
    end

    it "transforms 'company' add" do
      allow_any_instance_of(Account).to receive(:msp_enabled?).and_return(true)
      hypertrail_response = mock_enhanced_agent_response(agents_enhanced_proxy, 'update', { update: 'department_add' })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to eq(1)
        expect(transformed.first).to eq("Associated with company <strong>Finance</strong>")
      end
    end

    it "transforms 'company' remove" do
      allow_any_instance_of(Account).to receive(:msp_enabled?).and_return(true)
      hypertrail_response = mock_enhanced_agent_response(agents_enhanced_proxy, 'update', { update: 'department_remove' })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to eq(1)
        expect(transformed.first).to eq("Disassociated from company <strong>HR</strong>")
      end
    end

    it "transforms 'can see all tickets' change" do
      hypertrail_response = mock_enhanced_agent_response(agents_enhanced_proxy, 'update', { update: 'can_see_all_tickets_change' })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to eq(1)
        expect(transformed.first).to eq("Modified Can see all tickets from associated departments from <strong>No</strong> to <strong>Yes</strong>")
      end
    end

    it "transforms 'can see all tickets' change" do
      hypertrail_response = mock_enhanced_agent_response(agents_enhanced_proxy, 'update', { update: 'can_see_all_tickets_change_reverse' })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to eq(1)
        expect(transformed.first).to eq("Modified Can see all tickets from associated departments from <strong>Yes</strong> to <strong>No</strong>")
      end
    end

    it "transforms 'mobile' change" do
      new_mobile = Faker::PhoneNumber.cell_phone
      hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'mobile_phone_update', associated_object: {mobile: new_mobile}})
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to eq(1)
        user_id = agents_proxy.values.first.user_id
        old_mobile = @account.users.find_by(id: user_id).mobile
        expect(transformed.first).to eq(I18n.t("audit_log.agent.description_audit_enhanced.mobile_phone_update", old_mobile: old_mobile, new_mobile: new_mobile))
      end
    end
    it "transforms 'mobile' change" do
      new_mobile = nil
      hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'mobile_phone_update', associated_object: {mobile: new_mobile}})
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to eq(1)
        user_id = agents_proxy.values.first.user_id
        old_mobile = @account.users.find_by(id: user_id).mobile
        expect(transformed.first).to eq(I18n.t("audit_log.agent.description_audit_enhanced.mobile_phone_update", old_mobile: old_mobile, new_mobile: I18n.t("activities.none")))
      end
    end
    it "transforms 'mobile' change" do
      new_mobile = Faker::PhoneNumber.cell_phone
      hypertrail_response = mock_enhanced_agent_response(agents_enhanced_proxy, 'update', { update: 'mobile_phone_update', associated_object: {mobile: new_mobile}})
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to eq(1)
        old_mobile = I18n.t("activities.none")
        expect(transformed.first).to eq(I18n.t("audit_log.agent.description_audit_enhanced.mobile_phone_update", old_mobile: old_mobile, new_mobile: new_mobile))
      end
    end

    it "transforms 'vip_user' change" do
      new_vip_status = FactoryBot.build(:user, vip_user: true)
      new_vip_status.save
      hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'mark_as_vip_update', associated_object: {vip_user: new_vip_status.vip_user}})
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to eq(1)
        user_id = agents_proxy.values.first.user_id
        old_vip_status = @account.users.find_by(id: user_id).vip_user
        expect(transformed.first).to eq(I18n.t("audit_log.agent.description_audit_enhanced.mark_as_vip_update", old_status: if old_vip_status then "Yes" else "No" end, new_status: if new_vip_status.vip_user then "Yes" else "No" end))
      end
    end
    it "transforms 'vip_user' change" do
      new_vip_status = FactoryBot.build(:user, vip_user: false)
      hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'mark_as_vip_update', associated_object: {vip_user: new_vip_status.vip_user}})
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to eq(1)
        user_id = agents_proxy.values.first.user_id
        old_vip_status = @account.users.find_by(id: user_id).vip_user
        expect(transformed.first).to eq(I18n.t("audit_log.agent.description_audit_enhanced.mark_as_vip_update", old_status: if old_vip_status then "Yes" else "No" end, new_status: if new_vip_status.vip_user then "Yes" else "No" end))
      end
    end
    it "transforms 'vip_user' change" do
      new_vip_status = FactoryBot.build(:user, vip_user: true)
      new_vip_status.save
      hypertrail_response = mock_enhanced_agent_response(agents_enhanced_proxy, 'update', { update: 'mark_as_vip_update', associated_object: {vip_user: new_vip_status.vip_user}})
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to eq(1)
        user_id = agents_enhanced_proxy.values.first.user_id
        old_vip_status = @account.users.find_by(id: user_id).vip_user
        expect(transformed.first).to eq(I18n.t("audit_log.agent.description_audit_enhanced.mark_as_vip_update", old_status: if old_vip_status then "Yes" else "No" end, new_status: if new_vip_status.vip_user then "Yes" else "No" end))
      end
    end

    it "transforms 'address' change" do
      new_address = Faker::Address.street_address
      hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'address_update', associated_object: {address: new_address}})
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to eq(1)
        user_id = agents_proxy.values.first.user_id
        old_address = @account.users.find_by(id: user_id).address
        expect(transformed.first).to eq(I18n.t("audit_log.agent.description_audit_enhanced.address_update", from_addr: old_address, to_addr: new_address))
      end
    end
    it "transforms 'address' change" do
      new_address = nil
      hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'address_update', associated_object: {address: new_address}})
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to eq(1)
        user_id = agents_proxy.values.first.user_id
        old_address = @account.users.find_by(id: user_id).address
        expect(transformed.first).to eq(I18n.t("audit_log.agent.description_audit_enhanced.address_update", from_addr: old_address, to_addr: I18n.t("activities.none")))
      end
    end
    it "transforms 'address' change" do
      new_address = Faker::Address.street_address
      hypertrail_response = mock_enhanced_agent_response(agents_enhanced_proxy, 'update', { update: 'address_update', associated_object: {address: new_address}})
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to eq(1)
        old_address = I18n.t("activities.none")
        expect(transformed.first).to eq(I18n.t("audit_log.agent.description_audit_enhanced.address_update", from_addr: old_address, to_addr: new_address))
      end
    end

    it "transforms 'description' change" do
      new_description = Faker::Lorem.characters(number: 20)
      hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'background_info_update', associated_object: {description: new_description}})
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        user_id = agents_proxy.values.first.user_id
        old_description = @account.users.find_by(id: user_id).description
        expect(transformed.first).to eq(I18n.t("audit_log.agent.description_audit_enhanced.background_info_update", old_info: old_description, new_info: new_description))
      end
    end
    it "transforms 'description' change" do
      new_description = nil
      hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'background_info_update', associated_object: {description: new_description}})
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        user_id = agents_proxy.values.first.user_id
        old_description = @account.users.find_by(id: user_id).description
        expect(transformed.first).to eq(I18n.t("audit_log.agent.description_audit_enhanced.background_info_update", old_info: old_description, new_info: I18n.t("activities.none")))
      end
    end
    it "transforms 'description' change" do
      new_description = Faker::Lorem.characters(number: 20)
      hypertrail_response = mock_enhanced_agent_response(agents_enhanced_proxy, 'update', { update: 'background_info_update', associated_object: {description: new_description}})
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        old_description = I18n.t("activities.none")
        expect(transformed.first).to eq(I18n.t("audit_log.agent.description_audit_enhanced.background_info_update", old_info: old_description, new_info: new_description))
      end
    end

    it "transforms 'signature_html' change" do
      new_signature = Faker::Lorem.characters(number: 30)
      hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'signature_update_summary', associated_object: {signature_html: new_signature}})
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        expect(transformed.first).to eq(I18n.t("audit_log.agent.description_audit_enhanced.signature_update_summary"))
      end
    end
    it "transforms 'signature_html' change" do
      new_signature = nil
      hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'signature_update_summary', associated_object: {signature_html: new_signature}})
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform&.dig(:changes)
        expect(transformed).to eq(nil)
      end
    end

    it "transforms 'language' change" do
      new_language = FactoryBot.build(:user, name: 'jhony')
      new_language.save
      hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'language_update', associated_object: {language: new_language.language}})
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        user_id = agents_proxy.values.first.user_id
        old_language = @account.users.find_by(id: user_id).language
        expect(transformed.first).to eq(I18n.t("audit_log.agent.description_audit_enhanced.language_update", old_language: Language.by_code("#{old_language}").name, new_language: Language.by_code("#{new_language.language}").name))
      end
    end

    it "transforms 'language' change from nil" do
      new_language = FactoryBot.build(:user, name: 'jhony')
      new_language.save
      hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'language_nil_update', associated_object: {language: new_language.language}})
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        old_language = 'None'
        expect(transformed.first).to eq(I18n.t("audit_log.agent.description_audit_enhanced.language_update", old_language: old_language, new_language: Language.by_code("#{new_language.language}").name))
      end
    end

    it "transforms 'language' change to nil" do
      new_language = 'None'
      hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'language_update', associated_object: {language: nil}})
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        user_id = agents_proxy.values.first.user_id
        old_language = @account.users.find_by(id: user_id).language
        expect(transformed.first).to eq(I18n.t("audit_log.agent.description_audit_enhanced.language_update", old_language: Language.by_code("#{old_language}").name, new_language: new_language))
      end
    end

    it "transforms 'reporting_manager_id' change" do
      new_manager = add_new_user(@account, { name: "auditLog" + Faker::Name.name })
      new_manager.save
      hypertrail_response = mock_enhanced_agent_response(agents_enhanced_proxy, 'update', { update: 'reporting_manager_update', associated_object: {reporting_manager_id: new_manager.id}})
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        old_manager = I18n.t("activities.none")
        expect(transformed.first).to eq(I18n.t("audit_log.agent.description_audit_enhanced.reporting_manager_update", old_manager: old_manager, new_manager: new_manager.name ))
      end
    end
    it "transforms 'reporting_manager_id' change" do
      new_manager = nil
      hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'reporting_manager_update', associated_object: {reporting_manager_id: new_manager}})
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        user_id = agents_proxy.values.first.reporting_manager_id
        old_manager = @account.users.find_by(id: user_id)&.name.presence || "(#{I18n.t("common_js_translations.deleted_reporting_manager")})"
        expect(transformed.first).to eq(I18n.t("audit_log.agent.description_audit_enhanced.reporting_manager_update", old_manager: old_manager, new_manager: I18n.t("activities.none") ))
      end
    end
    it "transforms 'reporting_manager_id' change" do
      new_manager = add_new_user(@account, { name: "auditLog" + Faker::Name.name })
      new_manager.save
      hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'reporting_manager_update', associated_object: {reporting_manager_id: new_manager.id}})
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        user_id = agents_proxy.values.first.reporting_manager_id
        old_manager = @account.users.find_by(id: user_id)&.name.presence || "(#{I18n.t("common_js_translations.deleted_reporting_manager")})"
        expect(transformed.first).to eq(I18n.t("audit_log.agent.description_audit_enhanced.reporting_manager_update", old_manager: old_manager, new_manager: new_manager.name ))
      end
    end
    it "transforms 'location_id' change" do
      new_location = FactoryBot.build(:cmdb_location, name: 'us')
      new_location.save
      hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'location_update', associated_object: {location_id: new_location.id}})
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        old_location = I18n.t("activities.none")
        expect(transformed.first).to eq(I18n.t("audit_log.agent.description_audit_enhanced.location_update", old_location: old_location, new_location: new_location.name))
      end
    end
    it "transforms 'location_id' change" do
      new_location = nil
      hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'location_update', associated_object: {location_id: new_location}})
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        old_location = I18n.t("activities.none")
        expect(transformed.first).to eq(I18n.t("audit_log.agent.description_audit_enhanced.location_update", old_location: old_location, new_location: I18n.t("activities.none")))
      end
    end
    it "transforms 'location_id' change" do
      new_location = rand 100..500
      hypertrail_response = mock_enhanced_agent_response(agents_enhanced_proxy, 'update', { update: 'location_update', associated_object: {location_id: new_location}})
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        user_id = agents_enhanced_proxy.values.first.location_id
        old_location = @account.cmdb_locations.find_by(id: user_id).name
        expect(transformed.first).to eq(I18n.t("audit_log.agent.description_audit_enhanced.location_update", old_location: old_location, new_location: "(#{I18n.t("common_js_translations.deleted_location")})"))
      end
    end
    it "transforms 'scoreboard_level_id' change" do
      new_level = @account.scoreboard_levels.new(name: 'Beginner')
      new_level.save
      hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'level_update', associated_object: {scoreboard_level_id: new_level.id}})
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        user_id = agents_proxy.values.first.scoreboard_level_id
        old_level = @account.scoreboard_levels.find_by(id: user_id).name
        expect(transformed.first).to eq(I18n.t("audit_log.agent.description_audit_enhanced.level_update", old_level: old_level, new_level: new_level.name))
      end
    end
    it "transforms 'scoreboard_level_id' change" do
      new_level = nil
      hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'level_update', associated_object: {scoreboard_level_id: new_level}})
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        user_id = agents_proxy.values.first.scoreboard_level_id
        old_level = @account.scoreboard_levels.find_by(id: user_id).name
        expect(transformed.first).to eq(I18n.t("audit_log.agent.description_audit_enhanced.level_update", old_level: old_level, new_level: I18n.t("activities.none")))
      end
    end
    it "transforms 'scoreboard_level_id' change" do
      new_level = rand 100..500
      hypertrail_response = mock_enhanced_agent_response(agents_enhanced_proxy, 'update', { update: 'level_update', associated_object: {scoreboard_level_id: new_level}})
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        old_level = I18n.t("activities.none")
        expect(transformed.first).to eq(I18n.t("audit_log.agent.description_audit_enhanced.level_update", old_level: old_level, new_level: "(#{I18n.t("common_js_translations.deleted_level")})" ))
      end
    end
    it "transforms 'scoreboard_level_id' change" do
      new_level = FactoryBot.build(:agent, scoreboard_level_id: 100)
      new_level.save
      Agent.skip_callback(:save, :after, :update_agent_levelup, raise: false)
      hypertrail_response = mock_enhanced_agent_response_safe(agents_enhanced_proxy_safe, 'update', { update: 'level_update', associated_object: {scoreboard_level_id: new_level.scoreboard_level_id}})
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        expect(transformed.first).to eq(I18n.t("audit_log.agent.description_audit_enhanced.level_update", old_level: "(#{I18n.t("common_js_translations.deleted_level")})", new_level: "(#{I18n.t("common_js_translations.deleted_level")})"))
      end
    end
    it "transforms 'time_zone' change" do
      new_time_zone = Faker::Address.time_zone
      hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'time_zone_update', associated_object: {time_zone: new_time_zone}})
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        user_id = agents_proxy.values.first.user_id
        old_time_zone = @account.users.find_by(id: user_id).time_zone
        expect(transformed.first).to eq(I18n.t("audit_log.agent.description_audit_enhanced.time_zone_update", old_time_zone: old_time_zone, new_time_zone: new_time_zone))
      end
    end
    it "transforms 'text_uc01' change time_format 24h with last_app_login_time" do
      new_time_format = FactoryBot.build(:user, { time_format: '24h'})
      new_time_format.save
      hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'time_format_update', associated_object: {time_format: new_time_format.text_uc01[:user_preferences][:time_format]}})
      hypertrail_response[:data][0][:content][:changes][:text_uc01].first[:user_preferences].merge!("last_app_login_time": "2023-02-09 07:24:03 UTC")
      hypertrail_response[:data][0][:content][:changes][:text_uc01].second[:user_preferences].merge!("last_app_login_time": "2023-02-09 07:24:05 UTC")
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        expect(transformed.first).to eq(I18n.t("audit_log.agent.description_audit_enhanced.last_app_login_update"))
      end
    end

    it "transforms 'text_uc01' change time_format 12h with last_app_login_time" do
      new_time_format = FactoryBot.build(:user, { time_format: '12h'})
      new_time_format.save
      hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'time_format_update', associated_object: {time_format: new_time_format.text_uc01[:user_preferences][:time_format]}})
      hypertrail_response[:data][0][:content][:changes][:text_uc01].first[:user_preferences].merge!("last_app_login_time": "2023-02-09 07:24:03 UTC")
      hypertrail_response[:data][0][:content][:changes][:text_uc01].second[:user_preferences].merge!("last_app_login_time": "2023-02-09 07:24:03 UTC")
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        expect(transformed.first).to eq(I18n.t("audit_log.agent.description_audit_enhanced.agent_preferences"))
      end
    end
    it "transforms 'text_uc01' change" do
      new_time_format = '24T'
      hypertrail_response = mock_enhanced_agent_response(agents_enhanced_proxy, 'update', { update: 'time_format_update', associated_object: {time_format: new_time_format}})
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        user_id = agents_proxy.values.first.user_id
        old_time_format = @account.users.find_by(id: user_id).time_format
        expect(transformed.first).to eq(I18n.t("audit_log.agent.description_audit_enhanced.time_format_update", old_time_format: "#{old_time_format&.chomp('h')}-#{I18n.t("date.hour").capitalize}", new_time_format: "#{new_time_format}-#{I18n.t("date.hour").capitalize}"))
      end
    end
    it "transforms 'text_uc01' change with nil new time format" do
      new_time_format = nil
      hypertrail_response = mock_enhanced_agent_response(agents_enhanced_proxy, 'update', { update: 'time_format_update', associated_object: {time_format: new_time_format}})
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        user_id = agents_proxy.values.first.user_id
        old_time_format = @account.users.find_by(id: user_id).time_format
        expect(transformed.first).to eq(I18n.t("audit_log.agent.description_audit_enhanced.time_format_update", old_time_format: "#{old_time_format&.chomp('h')}-#{I18n.t("date.hour").capitalize}", new_time_format: "#{new_time_format}-#{I18n.t("date.hour").capitalize}"))
      end
    end
    it "transforms 'text_uc01' change with 24h new time format" do
      new_time_format = '24h'
      Agent.skip_callback(:save, :after, :update_agent_levelup, raise: false)
      hypertrail_response = mock_enhanced_agent_response_safe(agents_enhanced_proxy_safe, 'update', { update: 'time_format_update', associated_object: {time_format: new_time_format}})
      hypertrail_response[:data][0][:content][:changes][:text_uc01].first[:user_preferences][:time_format] = nil
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        expect(transformed.first).to eq(I18n.t("audit_log.agent.description_audit_enhanced.time_format_update", old_time_format: "-#{I18n.t("date.hour").capitalize}", new_time_format: "#{new_time_format&.chomp('h')}-#{I18n.t("date.hour").capitalize}"))
      end
    end

    it "transforms 'assumed agent'" do
      assumed_name = Faker::Name.name
      hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'assumed_agent', associated_object: {name: assumed_name} })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        user_id = agents_proxy.values.first.user_id
        original_name = @account.users.find_by(id: user_id).name
        expect(transformed.first).to eq(I18n.t("audit_log.agent.description_audit_enhanced.assumed_agent", original_user: original_name, assumed_user: assumed_name))
      end
    end

    it "transforms 'reverted_agent'" do
      assumed_name = Faker::Name.name
      hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'reverted_agent', associated_object: {name: assumed_name} })
      hypertrail_response[:data].map do |entry|
        user_id = agents_proxy.values.first.user_id
        original_name = @account.users.find_by(id: user_id).name
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        expect(transformed.first).to eq(I18n.t("audit_log.agent.description_audit_enhanced.reverted_agent", original_user: original_name))
      end
    end

    it "transforms 'email' change" do
      new_email = Faker::Internet.email
      hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'email_change', associated_object: {email: new_email} })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        user_id = agents_proxy.values.first.user_id
        old_email = @account.users.find_by(id: user_id).email
        expect(transformed.first).to eq(I18n.t("audit_log.agent.description_audit_enhanced.email_update", agent_old_email: old_email, agent_new_email: new_email))
      end
    end

    it "transforms 'group' association" do
      hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'group_association', associated_object: dummy_group })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).not_to eql(0)
        user_id = agents_proxy.values.first.user_id
        agent_info = @account.users.find_by(id: user_id)
        expect(transformed.first).to eq(I18n.t("audit_log.agent.description_audit_enhanced.group_association",  agent_name: agent_info.name, agent_email: agent_info.email, group_name: dummy_group.name, as_type: I18n.t("agent.member_scope")))
      end
    end
    it "transforms 'group' association" do
      hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'group_association_team', associated_object: dummy_group })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).not_to eql(0)
        user_id = agents_proxy.values.first.user_id
        agent_info = @account.users.find_by(id: user_id)
        expect(transformed.first).to eq(I18n.t("audit_log.agent.description_audit_enhanced.group_association",  agent_name: agent_info.name, agent_email: agent_info.email, group_name: dummy_group.name, as_type: I18n.t("agent.observer_scope")))
      end
    end
    it "transforms 'group' modification" do
      hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'group_modification', associated_object: dummy_group })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).not_to eql(0)
        user_id = agents_proxy.values.first.user_id
        agent_info = @account.users.find_by(id: user_id)
        expect(transformed.first).to eq(I18n.t("audit_log.agent.description_audit_enhanced.group_modification",  agent_name: agent_info.name, agent_email: agent_info.email, group_name: dummy_group.name, from: I18n.t("agent.observer_scope"), to: I18n.t("agent.member_scope")))
      end
    end
    it "transforms 'group' modification" do
      hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'group_modification_team', associated_object: dummy_group })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).not_to eql(0)
        user_id = agents_proxy.values.first.user_id
        agent_info = @account.users.find_by(id: user_id)
        expect(transformed.first).to eq(I18n.t("audit_log.agent.description_audit_enhanced.group_modification",  agent_name: agent_info.name, agent_email: agent_info.email, group_name: dummy_group.name, from: I18n.t("agent.member_scope"), to: I18n.t("agent.observer_scope")))
      end
    end
    it "transforms 'group' disassociation" do
      hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'group_disassociation', associated_object: dummy_group })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).not_to eql(0)
        user_id = agents_proxy.values.first.user_id
        agent_info = @account.users.find_by(id: user_id)
        expect(transformed.first).to eq(I18n.t("audit_log.agent.description_audit_enhanced.group_disassociation",  agent_name: agent_info.name, agent_email: agent_info.email, group_name: dummy_group.name, as_type: I18n.t("agent.member_scope")))
      end
    end
    it "transforms 'group' disassociation" do
      hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'group_disassociation_team', associated_object: dummy_group })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).not_to eql(0)
        user_id = agents_proxy.values.first.user_id
        agent_info = @account.users.find_by(id: user_id)
        expect(transformed.first).to eq(I18n.t("audit_log.agent.description_audit_enhanced.group_disassociation",  agent_name: agent_info.name, agent_email: agent_info.email, group_name: dummy_group.name, as_type: I18n.t("agent.observer_scope")))
      end
    end

    it "transforms 'role with scope and group' association" do
      hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'role_association_with_scope_groups', associated_object: dummy_role })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).not_to eql(0)
        user_id = agents_proxy.values.first.user_id
        agent_info = @account.users.find_by(id: user_id)
        expect(transformed.first).to eq(I18n.t("audit_log.agent.description_audit_enhanced.role_association",  agent_name: agent_info.name, agent_email: agent_info.email, role_name: dummy_role.name, for_scope: "in the groups (deleted group)"))
      end
    end

    it "transforms 'role with scope and invalid group' association" do
      hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'role_association_with_scope_invalid_groups', associated_object: dummy_role })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).not_to eql(0)
        user_id = agents_proxy.values.first.user_id
        agent_info = @account.users.find_by(id: user_id)
        expect(transformed.first).to eq(I18n.t("audit_log.agent.description_audit_enhanced.role_association",  agent_name: agent_info.name, agent_email: agent_info.email, role_name: dummy_role.name, for_scope: "across all groups in the service desk (deleted group)"))
      end
    end

    it "transforms 'role with scope' association" do
      hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'role_association_with_scope', associated_object: dummy_role })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).not_to eql(0)
        user_id = agents_proxy.values.first.user_id
        agent_info = @account.users.find_by(id: user_id)
        expect(transformed.first).to eq(I18n.t("audit_log.agent.description_audit_enhanced.role_association",  agent_name: agent_info.name, agent_email: agent_info.email, role_name: dummy_role.name, for_scope: "across all groups in the service desk "))
      end
    end

    it "transforms 'multiple roles with scope and invalid groups' association" do
      hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'multiple_role_association_with_scope_invalid_groups', associated_object: dummy_role })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).not_to eql(0)
        user_id = agents_proxy.values.first.user_id
        agent_info = @account.users.find_by(id: user_id)
        expect(transformed.second).to eq(I18n.t("audit_log.agent.description_audit_enhanced.role_association",  agent_name: agent_info.name, agent_email: agent_info.email, role_name: dummy_role.name, for_scope: "across all groups in the service desk (deleted group)" ))
        expect(transformed.third).to eq(I18n.t("audit_log.agent.description_audit_enhanced.role_association",  agent_name: agent_info.name, agent_email: agent_info.email, role_name: dummy_role.name, for_scope: "across all groups in the service desk (deleted group)" ))
        expect(transformed.fourth).to eq(I18n.t("audit_log.agent.description_audit_enhanced.role_association",  agent_name: agent_info.name, agent_email: agent_info.email, role_name: dummy_role.name, for_scope: "across all groups in the service desk (deleted group)" ))
      end
    end

    it "transforms 'role with scope and groups' disassociation" do
      hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'role_disassociation_with_scope_groups', associated_object: dummy_role })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).not_to eql(0)
        user_id = agents_proxy.values.first.user_id
        agent_info = @account.users.find_by(id: user_id)
        expect(transformed.first).to eq(I18n.t("audit_log.agent.description_audit_enhanced.role_disassociation",  agent_name: agent_info.name, agent_email: agent_info.email, role_name: dummy_role.name, for_scope: "in the groups (deleted group)" ))
      end
    end

    it "transforms 'role with scope' disassociation" do
      hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'role_disassociation_with_scope', associated_object: dummy_role })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).not_to eql(0)
        user_id = agents_proxy.values.first.user_id
        agent_info = @account.users.find_by(id: user_id)
        expect(transformed.first).to eq(I18n.t("audit_log.agent.description_audit_enhanced.role_disassociation",  agent_name: agent_info.name, agent_email: agent_info.email, role_name: dummy_role.name, for_scope: "across all groups in the service desk " ))
      end
    end

    it "transforms 'role with scope invalid groups' disassociation" do
      hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'role_disassociation_with_scope_invalid_groups', associated_object: dummy_role })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).not_to eql(0)
        user_id = agents_proxy.values.first.user_id
        agent_info = @account.users.find_by(id: user_id)
        expect(transformed.first).to eq(I18n.t("audit_log.agent.description_audit_enhanced.role_disassociation",  agent_name: agent_info.name, agent_email: agent_info.email, role_name: dummy_role.name, for_scope: "across all groups in the service desk (deleted group)" ))
      end
    end

    it "transforms multiple 'role with scope and groups' disassociation" do
      hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'multiple_role_disassociation_with_scope_groups', associated_object: dummy_role })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).not_to eql(0)
        user_id = agents_proxy.values.first.user_id
        agent_info = @account.users.find_by(id: user_id)
        expect(transformed.second).to eq(I18n.t("audit_log.agent.description_audit_enhanced.role_disassociation",  agent_name: agent_info.name, agent_email: agent_info.email, role_name: dummy_role.name, for_scope: "in the groups (deleted group)"  ))
        expect(transformed.third).to eq(I18n.t("audit_log.agent.description_audit_enhanced.role_disassociation",  agent_name: agent_info.name, agent_email: agent_info.email, role_name: dummy_role.name, for_scope: "in the groups (deleted group)" ))
        expect(transformed.fourth).to eq(I18n.t("audit_log.agent.description_audit_enhanced.role_disassociation",  agent_name: agent_info.name, agent_email: agent_info.email, role_name: dummy_role.name, for_scope: "in the groups (deleted group)" ))
      end
    end

    it "transforms multiple 'role with scope' disassociation" do
      hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'multiple_role_disassociation_with_scope', associated_object: dummy_role })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).not_to eql(0)
        user_id = agents_proxy.values.first.user_id
        agent_info = @account.users.find_by(id: user_id)
        expect(transformed.second).to eq(I18n.t("audit_log.agent.description_audit_enhanced.role_disassociation",  agent_name: agent_info.name, agent_email: agent_info.email, role_name: dummy_role.name, for_scope: "across all groups in the service desk "  ))
        expect(transformed.third).to eq(I18n.t("audit_log.agent.description_audit_enhanced.role_disassociation",  agent_name: agent_info.name, agent_email: agent_info.email, role_name: dummy_role.name, for_scope: "across all groups in the service desk " ))
        expect(transformed.fourth).to eq(I18n.t("audit_log.agent.description_audit_enhanced.role_disassociation",  agent_name: agent_info.name, agent_email: agent_info.email, role_name: dummy_role.name, for_scope: "across all groups in the service desk " ))
      end
    end

    it "transforms multiple 'role with scope invalid groups' disassociation" do
      hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'multiple_role_disassociation_with_scope_invalid_groups', associated_object: dummy_role })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).not_to eql(0)
        user_id = agents_proxy.values.first.user_id
        agent_info = @account.users.find_by(id: user_id)
        expect(transformed.second).to eq(I18n.t("audit_log.agent.description_audit_enhanced.role_disassociation",  agent_name: agent_info.name, agent_email: agent_info.email, role_name: dummy_role.name, for_scope: "across all groups in the service desk (deleted group)"  ))
        expect(transformed.third).to eq(I18n.t("audit_log.agent.description_audit_enhanced.role_disassociation",  agent_name: agent_info.name, agent_email: agent_info.email, role_name: dummy_role.name, for_scope: "across all groups in the service desk (deleted group)" ))
        expect(transformed.fourth).to eq(I18n.t("audit_log.agent.description_audit_enhanced.role_disassociation",  agent_name: agent_info.name, agent_email: agent_info.email, role_name: dummy_role.name, for_scope: "across all groups in the service desk (deleted group)" ))
      end
    end

    it "transforms opt in of analytics" do
      hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'opt_in_for_analytics' })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).not_to eql(0)
        transformed.each do |str|
          user_id = agents_proxy.values.first.user_id
          agent_name = @account.users.find_by(id: user_id).name
          expect(str.first).to eq(I18n.t("audit_log.agent.description_audit_enhanced.opt_in_for_analytics",  type: I18n.t('Agent'), user_name: agent_name))
        end
      end
    end

    it "transforms opt out for analytics" do
      hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'opt_out_of_analytics' })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).not_to eql(0)
        transformed.each do |str|
          user_id = agents_proxy.values.first.user_id
          agent_name = @account.users.find_by(id: user_id).name
          expect(str.first).to eq(I18n.t("audit_log.agent.description_audit_enhanced.opt_out_of_analytics",  type: I18n.t('Agent'), user_name: agent_name))
        end
      end
    end

    it "transforms 'custom_field text' change" do
      cf = "cf_str01"
      cf_state_change = %w[abc xyz]
      custom_field = ContactField.new()
      custom_field.account_id = @account.id
      custom_field.name = "cf_org_custom_text"
      custom_field.column_name = cf
      custom_field.label = "Org Custom Text"
      allow_any_instance_of(ContactForm).to receive(:custom_contact_fields).and_return([custom_field])
      associated_object = {cf_column_name: cf, cf_change: cf_state_change, custom_fields: [ {type: 'text', column: cf, label: 'Org Custom Text'} ] }
      hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'custom_fields', associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        value = [I18n.t("activities.none"), I18n.t("activities.none")]
        (0..1).each do |i|
          value[i] = cf_state_change[i] if !cf.nil? && !cf_state_change[i].nil?
        end
        humanized_changes = I18n.t('audit_log.agent.description_audit_enhanced.custom_field_update', **{
          field_name: custom_field[:label],
          old_info: value[0],
          new_info: value[1]
        }) if cf.to_s&.include?("cf_") && value[0] != value[1]
        expect(transformed.first).to eq(humanized_changes)
      end
    end

    it "transforms 'custom_field deletion condition' change" do
      cf = "cf_str01"
      cf_state_change = %w[abc xyz]
      custom_field = ContactField.new()
      custom_field.account_id = @account.id
      custom_field.name = "cf_org_custom_text"
      custom_field.column_name = cf
      custom_field.label = "Org Custom Text"
      allow_any_instance_of(ContactForm).to receive(:custom_contact_fields).and_return([custom_field])
      associated_object = {cf_column_name: cf, cf_change: cf_state_change, custom_fields: [ {type: 'text', column: cf, label: 'Org Custom Text'} ] }
      hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'custom_fields', associated_object: associated_object })
      val = {"" => %w[abc xyz] }
      hypertrail_response[:data][0][:content][:changes][:custom_fields].replace(val)
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        expect(transformed.first).to eq("Modified (deleted field) from <strong>abc</strong> to <strong>xyz</strong>")
      end
    end

    it "transforms 'custom_field text' change" do
      cf = "cf_str01"
      cf_state_change = %w[abc abc]
      custom_field = ContactField.new()
      custom_field.account_id = @account.id
      custom_field.name = "cf_org_custom_text"
      custom_field.column_name = cf
      custom_field.label = "Org Custom Text"
      allow_any_instance_of(ContactForm).to receive(:custom_contact_fields).and_return([custom_field])
      associated_object = {cf_column_name: cf, cf_change: cf_state_change, custom_fields: [ {type: 'text', column: cf, label: 'Org Custom Text'} ] }
      hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'custom_fields', associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform&.dig(:changes)
        expect(transformed).to eq(nil)
        value = [I18n.t("activities.none"), I18n.t("activities.none")]
        (0..1).each do |i|
          value[i] = cf_state_change[i] if !cf.nil? && !cf_state_change[i].nil?
        end
        humanized_changes = I18n.t('audit_log.agent.description_audit_enhanced.custom_field_update', **{
          field_name: custom_field[:label],
          old_info: value[0],
          new_info: value[1]
        }) if cf.to_s&.include?("cf_") && value[0] != value[1]
        expect(transformed&.first).to eq(humanized_changes)
      end
    end

    it "transforms 'custom_field text' update" do
      cf = "cf_str01"
      cf_state_change = %w[abc xyz]
      custom_field = ContactField.new()
      custom_field.account_id = @account.id
      custom_field.name = "cf_org_custom_text"
      custom_field.column_name = cf
      custom_field.label = "Org Custom Text"
      allow_any_instance_of(User).to receive_message_chain(:non_viewable_contact_fields, :map).and_return([custom_field[:name]])
      associated_object = {cf_column_name: custom_field.name, cf_change: cf_state_change, custom_fields: [ {type: 'text', column: cf, label: 'Org Custom Text', name: custom_field.name} ] }
      hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'custom_fields', associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform&.dig(:changes)
        expect(transformed.last).to eq(I18n.t("audit_log.agent.description_audit_enhanced.custom_field_update_pvt_msg",  field_name: custom_field[:label]))
      end
    end

    it "transforms 'custom_field text' update for new central payload" do
      cf = "cf_str01"
      custom_field = ContactField.new()
      custom_field.account_id = @account.id
      custom_field.name = "cf_org_custom_text"
      custom_field.column_name = cf
      custom_field.label = "Org Custom Text"
      allow_any_instance_of(User).to receive_message_chain(:non_viewable_contact_fields, :map).and_return([custom_field[:name]])
      associated_object = {cf_column_name: custom_field.name, cf_change: '', custom_fields: [ {type: 'text', column: cf, label: 'Org Custom Text', name: custom_field.name}] }
      hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'custom_fields', associated_object: associated_object })
      hypertrail_response[:data].first[:content][:changes][:custom_fields] = [{name: custom_field.name, label: "Org Custom Text" , field_visibility: 1, column: cf, type: "text", value: %w(test1234 5678)} ]
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform&.dig(:changes)
        expect(transformed.last).to eq(I18n.t("audit_log.agent.description_audit_enhanced.custom_field_update_pvt_msg",  field_name: custom_field[:label]))
      end
    end

    it "transforms 'custom_field text' change" do
      cf = nil
      cf_state_change = [nil, nil]
      custom_field = ContactField.new()
      custom_field.account_id = @account.id
      custom_field.name = "cf_org_custom_text"
      custom_field.column_name = "cf_str01"
      custom_field.label = ""
      allow_any_instance_of(ContactForm).to receive(:custom_contact_fields).and_return([custom_field])
      associated_object = {cf_column_name: cf, cf_change: cf_state_change, custom_fields: [ {type: 'text', column: cf, label: 'Org Custom Text'} ] }
      hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'custom_fields', associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        value = [I18n.t("activities.none"), I18n.t("activities.none")]
        (0..1).each do |i|
          value[i] = cf_state_change[i] if !cf.nil? && !cf_state_change[i].nil?
        end
        humanized_changes = []
        humanized_changes << I18n.t('audit_log.agent.description_audit_enhanced.custom_field_update', **{
          field_name: custom_field[:label].presence || "(#{I18n.t("common_js_translations.deleted_field")})",
          old_info: value[0],
          new_info: value[1]
        }) if cf.blank? || (cf.to_s.include?("cf_") && value[0] != value[1])
        expect(transformed).to eq(humanized_changes)
      end
    end

    it "transforms 'custom_field text' change with cf_state_change as string" do
      cf = nil
      cf_state_change = "test"
      custom_field = ContactField.new()
      custom_field.account_id = @account.id
      custom_field.name = "cf_org_custom_text"
      custom_field.column_name = "cf_str01"
      custom_field.label = ""
      allow_any_instance_of(ContactForm).to receive(:custom_contact_fields).and_return([custom_field])
      associated_object = {cf_column_name: cf, cf_change: cf_state_change, custom_fields: [ {type: 'text', column: cf, label: 'Org Custom Text'} ] }
      hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'custom_fields', associated_object: associated_object, cf_state_change_array: true })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        value = [I18n.t("activities.none"), I18n.t("activities.none")]
        value[1] = cf_state_change
        humanized_changes = []
        humanized_changes << I18n.t(
          'audit_log.agent.description_audit_enhanced.custom_field_update',
          field_name: custom_field[:label].presence || "(#{I18n.t('common_js_translations.deleted_field')})",
          old_info: value[0],
          new_info: value[1]
        ) if cf.blank? || (cf.to_s.include?("cf_") && value[0] != value[1])
        expect(transformed).to eq(humanized_changes)
      end
    end

    it "transforms 'custom_field text' change" do
      cf = "text_uc01"
      cf_state_change = %w[abc xyz]
      custom_field = ContactField.new()
      custom_field.account_id = @account.id
      custom_field.name = "cf_org_custom_text"
      custom_field.column_name = cf
      custom_field.label = "Org Custom Text"
      allow_any_instance_of(ContactForm).to receive(:custom_contact_fields).and_return([custom_field])
      associated_object = {cf_column_name: cf, cf_change: cf_state_change, custom_fields: [ {type: 'text', column: cf, label: 'Org Custom Text'} ] }
      hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'custom_fields', associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform&.dig(:changes)
        expect(transformed).to eq(nil)
      end
    end

    it "transforms 'custom_field text' change" do
      cf = "text_uc01"
      cf_state_change = [nil, nil]
      custom_field = ContactField.new()
      custom_field.account_id = @account.id
      custom_field.name = "cf_org_custom_text"
      custom_field.column_name = cf
      custom_field.label = "Org Custom Text"
      allow_any_instance_of(ContactForm).to receive(:custom_contact_fields).and_return([custom_field])
      associated_object = {cf_column_name: cf, cf_change: cf_state_change, custom_fields: [ {type: 'text', column: cf, label: 'Org Custom Text'} ] }
      hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'custom_fields', associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform&.dig(:changes)
        expect(transformed).to eq(nil)
      end
    end

    it "transforms 'custom_field text' change" do
      cf = "cf_str01"
      cf_state_change = [nil, nil]
      custom_field = ContactField.new()
      custom_field.account_id = @account.id
      custom_field.name = "cf_org_custom_text"
      custom_field.column_name = cf
      custom_field.label = "Org Custom Text"
      allow_any_instance_of(ContactForm).to receive(:custom_contact_fields).and_return([custom_field])
      associated_object = {cf_column_name: cf, cf_change: cf_state_change, custom_fields: [ {type: 'text', column: cf, label: 'Org Custom Text'} ] }
      hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'custom_fields', associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform&.dig(:changes)
        expect(transformed).to eq(nil)
      end
    end

    it "transforms 'custom_field phone number' change" do
      cf = "cf_str01"
      cf_state_change = %w[<strong>None</strong> <strong><script>alert(1)</script></strong>]
      custom_field = ContactField.new()
      custom_field.account_id = @account.id
      custom_field.name = "cf_org_custom_text"
      custom_field.column_name = cf
      custom_field.label = "Org Custom Text"
      custom_field.field_type = "custom_phone_number"
      allow_any_instance_of(ContactForm).to receive(:custom_contact_fields).and_return([custom_field])
      associated_object = {cf_column_name: cf, cf_change: cf_state_change, custom_fields: [ {type: 'text', column: cf, label: 'Org Custom Text'} ] }
      hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'custom_fields', associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        value = [I18n.t("activities.none"), I18n.t("activities.none")]
        (0..1).each do |i|
          value[i] = cf_state_change[i] if !cf.nil? && !cf_state_change[i].nil?
        end
        humanized_changes = []
        humanized_changes << I18n.t('audit_log.agent.description_audit_enhanced.custom_field_update', **{
          field_name: custom_field[:label],
          old_info: CGI::escapeHTML(value[0]),
          new_info: CGI::escapeHTML(value[1])
        }) if cf.to_s&.include?("cf_") && value[0] != value[1]
        expect(transformed).to eq(humanized_changes)
      end
    end

    it "transforms 'custom_field text' change" do
      cf = "cf_str01"
      cf_state_change = %w[<strong>None</strong> <strong><script>alert(1)</script></strong>]
      custom_field = ContactField.new()
      custom_field.account_id = @account.id
      custom_field.name = "cf_org_custom_text"
      custom_field.column_name = cf
      custom_field.label = "Org Custom Text"
      custom_field.field_type = "custom_text"
      allow_any_instance_of(ContactForm).to receive(:custom_contact_fields).and_return([custom_field])
      associated_object = {cf_column_name: cf, cf_change: cf_state_change, custom_fields: [ {type: 'text', column: cf, label: 'Org Custom Text'} ] }
      hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'custom_fields', associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        value = [I18n.t("activities.none"), I18n.t("activities.none")]
        (0..1).each do |i|
          value[i] = cf_state_change[i] if !cf.nil? && !cf_state_change[i].nil?
        end
        humanized_changes = []
        humanized_changes << I18n.t('audit_log.agent.description_audit_enhanced.custom_field_update', **{
          field_name: custom_field[:label],
          old_info: CGI::escapeHTML(value[0]),
          new_info: CGI::escapeHTML(value[1])
        }) if cf.to_s&.include?("cf_") && value[0] != value[1]
        expect(transformed).to eq(humanized_changes)
      end
    end

    it "transforms 'custom_field security check for dropdown values' change" do
      cf = "cf_str01"
      cf_state_change = %w[<strong>None</strong> <strong><script>alert(1)</script></strong>]
      custom_field = ContactField.new()
      custom_field.account_id = @account.id
      custom_field.name = "cf_org_custom_dropdown"
      custom_field.column_name = cf
      custom_field.label = "Org Custom dropdown"
      custom_field.field_type = "custom_dropdown"
      allow_any_instance_of(ContactForm).to receive(:custom_contact_fields).and_return([custom_field])
      associated_object = {cf_column_name: cf, cf_change: cf_state_change, custom_fields: [ {type: 'dropdown', column: cf, label: 'Org Custom dropdown'} ] }
      hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'custom_fields', associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        value = [I18n.t("activities.none"), I18n.t("activities.none")]
        (0..1).each do |i|
          value[i] = cf_state_change[i] if !cf.nil? && !cf_state_change[i].nil?
        end
        humanized_changes = []
        humanized_changes << I18n.t('audit_log.agent.description_audit_enhanced.custom_field_update', **{
          field_name: custom_field[:label],
          old_info: value[0],
          new_info: value[1]
        }) if cf.to_s&.include?("cf_") && value[0] != value[1]
        expect(transformed).to eq(humanized_changes)
      end
    end

    it "transforms 'custom_field  security check for other string check' change" do
      cf = "cf_str01"
      cf_state_change = ["None", 123]
      custom_field = ContactField.new()
      custom_field.account_id = @account.id
      custom_field.name = "cf_org_custom_text"
      custom_field.column_name = cf
      custom_field.label = "Org Custom Text"
      allow_any_instance_of(ContactForm).to receive(:custom_contact_fields).and_return([custom_field])
      associated_object = {cf_column_name: cf, cf_change: cf_state_change, custom_fields: [ {type: 'text', column: cf, label: 'Org Custom Text'} ] }
      hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'custom_fields', associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        value = [I18n.t("activities.none"), I18n.t("activities.none")]
        (0..1).each do |i|
          value[i] = cf_state_change[i] if !cf.nil? && !cf_state_change[i].nil?
        end
        humanized_changes = []
        humanized_changes << I18n.t('audit_log.agent.description_audit_enhanced.custom_field_update', **{
          field_name: custom_field[:label],
          old_info: value[0],
          new_info: value[1]
        }) if cf.to_s&.include?("cf_") && value[0] != value[1]
        expect(transformed).to eq(humanized_changes)
      end
    end

    it "transforms 'custom_field date' change" do
      cf = "cf_date01"
      cf_state_change = []
      cf_state_change << ("Thu, 29 Jun 2023 10:00:00 EDT -04:00")
      cf_state_change << ("Thu, 30 Jun 2023 00:00:00 EDT -04:00")
      custom_field = ContactField.new()
      custom_field.account_id = @account.id
      custom_field.name = "cf_org_custom_date"
      custom_field.column_name = cf
      custom_field.label = "Org Custom Date"
      allow_any_instance_of(ContactForm).to receive(:custom_contact_fields).and_return([custom_field])
      associated_object = {cf_column_name: cf, cf_change: cf_state_change, custom_fields: [ {type: 'date', column: cf, label: 'Org Custom Date'} ] }
      hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'custom_fields', associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        value = [I18n.t("activities.none"), I18n.t("activities.none")]
        (0..1).each do |i|
          value[i] = custom_date_time_zone(cf_state_change[i].to_datetime, Account.current.date_type(:default_system_format)) if !cf.nil? && !cf_state_change[i].nil?
        end
        humanized_changes = I18n.t('audit_log.agent.description_audit_enhanced.custom_field_update', **{
          field_name: custom_field[:label],
          old_info: DateTime.parse(value[0]).strftime('%d %b, %Y'),
          new_info: DateTime.parse(value[1]).strftime('%d %b, %Y')
        }) if cf.to_s&.include?("cf_") && value[0] != value[1]
        expect(transformed.first).to eq(humanized_changes)
      end
    end

    it "transforms 'custom_field date' change" do
      cf = "cf_date01"
      # this time zone is "GMT - 5"
      cf_state_change = ['Thu, 29 Jun 2023 20:00:00'.in_time_zone("Indiana (East)"), 'Thu, 29 Jun 2023 00:00:00'.in_time_zone("Indiana (East)")]
      custom_field = ContactField.new()
      custom_field.account_id = @account.id
      custom_field.name = "cf_org_custom_date"
      custom_field.column_name = cf
      custom_field.label = "Org Custom Date"
      allow_any_instance_of(ContactForm).to receive(:custom_contact_fields).and_return([custom_field])
      (0..1).each do |i|
        cf_state_change[i] = ((i == 0) ? DateTime.parse(cf_state_change[i].utc.to_s).strftime('%d %b, %Y') : DateTime.parse(cf_state_change[i].to_s).strftime('%d %b, %Y'))
      end
      associated_object = {cf_column_name: cf, cf_change: cf_state_change, custom_fields: [ {type: 'date', column: cf, label: 'Org Custom Date'} ] }
      hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'custom_fields', associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        value = [I18n.t("activities.none"), I18n.t("activities.none")]
        (0..1).each do |i|
          value[i] = cf_state_change[i] if !cf.nil? && !cf_state_change[i].nil?
        end
        humanized_changes = I18n.t('audit_log.agent.description_audit_enhanced.custom_field_update', **{
          field_name: custom_field[:label],
          old_info: value[0],
          new_info: value[1]
        }) if cf.to_s&.include?("cf_") && value[0] != value[1]
        expect(transformed.first).to eq(humanized_changes)
      end
    end

    it "transforms 'custom_field checkbox' change" do
      cf = "cf_boolean01"
      cf_state_change = [false, true]
      custom_field = ContactField.new()
      custom_field.account_id = @account.id
      custom_field.name = "cf_org_custom_checkbox"
      custom_field.column_name = cf
      custom_field.label = "Org Custom Checkbox"
      allow_any_instance_of(ContactForm).to receive(:custom_contact_fields).and_return([custom_field])
      associated_object = {cf_column_name: cf, cf_change: cf_state_change, custom_fields: [ {type: 'checkbox', column: cf, label: 'Org Custom Checkbox'} ] }
      hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'custom_fields', associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        value = [I18n.t("activities.none"), I18n.t("activities.none")]
        (0..1).each do |i|
          if !cf.nil? && !cf_state_change[i].nil?
            value[i] = (cf_state_change[i].to_s == "true") ? I18n.t("itil.probe.yes_btn") : I18n.t("itil.probe.no_btn")
          end
        end
        humanized_changes = I18n.t('audit_log.agent.description_audit_enhanced.custom_field_update', **{
          field_name: custom_field[:label],
          old_info: value[0],
          new_info: value[1]
        }) if cf.to_s&.include?("cf_") && value[0] != value[1]
        expect(transformed.first).to eq(humanized_changes)
      end
    end

    it "transforms 'custom_field checkbox' change" do
      cf = "cf_boolean01"
      cf_state_change = [true, false]
      custom_field = ContactField.new()
      custom_field.account_id = @account.id
      custom_field.name = "cf_org_custom_checkbox"
      custom_field.column_name = cf
      custom_field.label = "Org Custom Checkbox"
      allow_any_instance_of(ContactForm).to receive(:custom_contact_fields).and_return([custom_field])
      associated_object = {cf_column_name: cf, cf_change: cf_state_change, custom_fields: [ {type: 'checkbox', column: cf, label: 'Org Custom Checkbox'} ] }
      hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'custom_fields', associated_object: associated_object })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        value = [I18n.t("activities.none"), I18n.t("activities.none")]
        (0..1).each do |i|
          if !cf.nil? && !cf_state_change[i].nil?
            value[i] = (cf_state_change[i].to_s == "true") ? I18n.t("itil.probe.yes_btn") : I18n.t("itil.probe.no_btn")
          end
        end
        humanized_changes = I18n.t('audit_log.agent.description_audit_enhanced.custom_field_update', **{
          field_name: custom_field[:label],
          old_info: value[0],
          new_info: value[1]
        }) if cf.to_s&.include?("cf_") && value[0] != value[1]
        expect(transformed.first).to eq(humanized_changes)
      end
    end

    it "transforms forget" do
      hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'forget' })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).not_to eql(0)
        transformed.each do |str|
          user_id = agents_proxy.values.first.user_id
          agent_name = @account.users.find_by(id: user_id).name
          expect(str.first).to eq(I18n.t("audit_log.agent.description_audit_enhanced.forget",  type: I18n.t('Agent'), user_name: agent_name))
        end
      end
    end
    it "transforms destroy" do
      hypertrail_response = mock_agent_response(agents_proxy, 'destroy')
      hypertrail_response[:data].map do |entry|
        entry[:content][:changes] = {}
        entry[:content][:changes][:deactivated] = true
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(1)
        user_id = agents_proxy.values.first.user_id
        user = @account.users.find_by(id: user_id)
        expect(transformed.first).to eq(I18n.t("audit_log.agent.description_audit_enhanced.deactivation",  agent_name: user.name, agent_email: user.email ))
      end
    end
    it "transforms general_agent_update_summary" do
      new_first_name = Faker::Name.name
      new_last_name = Faker::Name.name
      hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'name_change', associated_object: {first_name: new_first_name, last_name: new_last_name } })
      hypertrail_response[:data].map do |entry|
        transformed = klass.new(entry).transform[:changes]
        expect(transformed.size).to be(3)
        user_id = agents_proxy.values.first.user_id
        agent_name = @account.users.find_by(id: user_id).name
        expect(transformed.first).to eq(I18n.t("audit_log.agent.description_audit_enhanced.general_agent_update_summary", agent_name: agent_name))
      end
    end

    it "Add agent to workspace without roles" do

      hypertrail_response = mock_workspace_privilege_response('create', 'create_without_role', 2)
      transformed = klass.new(hypertrail_response[:data]).transform[:changes]
      expect(transformed.first).to eq(I18n.t("audit_log.workspace.create.agent", agent_name: 'hellboy', email: 'hellboy@gmail.com', workspace_name: 'IT'))
    end

    it "Add agent to workspace with roles" do

      hypertrail_response = mock_workspace_privilege_response('create', nil, 2)
      transformed = klass.new(hypertrail_response[:data]).transform[:changes]
      transformed = transformed.first.sub(" role ", "")
      expect(transformed).to eq("<span class = \"role-scope-change\">" + I18n.t("audit_log.workspace.create.agent_with_role", agent_name: 'hellboy', email: 'hellboy@gmail.com', workspace_name: 'IT', roles: "IT Agent<span class = 'no-bold'> (role) </span>across all groups in the service desk ").chomp("role") + "</span>")
    end

    it "Add agent to workspace as admin" do

      hypertrail_response = mock_workspace_privilege_response('create', 'create_without_role', nil, 'leader')
      transformed = klass.new(hypertrail_response[:data]).transform[:changes]
      expect(transformed.first).to eq(I18n.t("audit_log.workspace.create.admin", agent_name: 'hellboy', email: 'hellboy@gmail.com'))
    end

    it "Remove agent from workspace" do

      hypertrail_response = mock_workspace_privilege_response('destroy', nil, 2)
      transformed = klass.new(hypertrail_response[:data]).transform[:changes]
      expect(transformed.first).to eq(I18n.t("audit_log.workspace.destroy.agent", agent_name: 'hellboy', email: 'hellboy@gmail.com', workspace_name: 'IT'))
    end

    it "Remove agent from workspace as admin" do

      hypertrail_response = mock_workspace_privilege_response('destroy', nil, nil, 'leader')
      transformed = klass.new(hypertrail_response[:data]).transform[:changes]
      expect(transformed.first).to eq(I18n.t("audit_log.workspace.destroy.admin", agent_name: 'hellboy', email: 'hellboy@gmail.com'))
    end

    it "Add a role to agent in workspace" do

      hypertrail_response = mock_workspace_privilege_response('update', 'add_role', 2)
      transformed = klass.new(hypertrail_response[:data]).transform[:changes]
      expect(transformed.first).to eq("<span class = \"role-scope-change\">" + I18n.t("audit_log.workspace.update.agent_role_association", agent_name: 'hellboy', email: 'hellboy@gmail.com', roles: "IT Agent<span class = 'no-bold'> (role) </span>across all groups in the service desk ").chomp("role") + "</span>")
    end

    it "Add a role to agent in multiple workspace" do

      hypertrail_response = mock_workspace_privilege_response('update', 'add_role', 2)
      allow_any_instance_of(Account).to receive(:more_than_one_workspace?).and_return(true)
      transformed = klass.new(hypertrail_response[:data]).transform[:changes]
      expect(transformed.first).to eq("<span class = \"role-scope-change\">" + I18n.t("audit_log.workspace.update.agent_role_association", agent_name: 'hellboy', email: 'hellboy@gmail.com', roles: "IT Agent<span class = 'no-bold'> (role) </span>across the workspace ").chomp("role") + "</span>")
    end

    it "Add a role to agent in multiple workspace invalid check" do

      hypertrail_response = mock_workspace_privilege_response('update', 'add_role', 2)
      allow_any_instance_of(Account).to receive(:more_than_one_workspace?).and_return(nil)
      transformed = klass.new(hypertrail_response[:data]).transform[:changes]
      expect(transformed.first).to eq("<span class = \"role-scope-change\">" + I18n.t("audit_log.workspace.update.agent_role_association", agent_name: 'hellboy', email: 'hellboy@gmail.com', roles: "IT Agent<span class = 'no-bold'> (role) </span>across all groups in the service desk ").chomp("role") + "</span>")
    end

    it "Remove a role to agent in workspace" do

      hypertrail_response = mock_workspace_privilege_response('update', 'remove_role', 2)
      transformed = klass.new(hypertrail_response[:data]).transform[:changes]
      expect(transformed.first).to eq("<span class = \"role-scope-change\">" + I18n.t("audit_log.workspace.update.agent_role_disassociation", agent_name: 'hellboy', email: 'hellboy@gmail.com', roles: "Change Manager<span class = 'no-bold'> (role) </span>across all groups in the service desk ").chomp("role") + "</span>")
    end

    it "Remove a role to agent in multiple workspace" do

      hypertrail_response = mock_workspace_privilege_response('update', 'remove_role', 2)
      allow_any_instance_of(Account).to receive(:more_than_one_workspace?).and_return(true)
      transformed = klass.new(hypertrail_response[:data]).transform[:changes]
      expect(transformed.first).to eq("<span class = \"role-scope-change\">" + I18n.t("audit_log.workspace.update.agent_role_disassociation", agent_name: 'hellboy', email: 'hellboy@gmail.com', roles: "Change Manager<span class = 'no-bold'> (role) </span>across the workspace ").chomp("role") + "</span>")
    end

    it "Remove a role and Add a role in workspace" do

      hypertrail_response = mock_workspace_privilege_response('update', 'add_and_remove_roles', 2)
      transformed = klass.new(hypertrail_response[:data]).transform[:changes]
      expect(transformed.join).to include("<span class = \"role-scope-change\">" + I18n.t("audit_log.workspace.update.agent_role_disassociation", agent_name: 'hellboy', email: 'hellboy@gmail.com', roles: "IT Agent<span class = 'no-bold'> (role) </span>across all groups in the service desk ").chomp("role") + "</span>")
      expect(transformed.join).to include("<span class = \"role-scope-change\">" + I18n.t("audit_log.workspace.update.agent_role_association", agent_name: 'hellboy', email: 'hellboy@gmail.com', roles: "IT Supervisor<span class = 'no-bold'> (role) </span>across all groups in the service desk ").chomp("role") + "</span>")
    end

    it "description should be empty if roles are not present while update" do

      hypertrail_response = mock_workspace_privilege_response('update')
      transformed = klass.new(hypertrail_response[:data]).transform&.dig(:changes)
      expect(transformed).to eq(nil)
    end

    it "should give nil if action is invalid" do

      hypertrail_response = mock_workspace_privilege_response('create_with_role')
      transformed = klass.new(hypertrail_response[:data]).transform&.dig(:changes)
      expect(transformed).to eq(nil)
    end

    it "should return workspace_name if groups are adding to agent" do

      new_user = FactoryBot.build(:agent, id: 100)
      new_user.save
      dummy_entry =
        {
          "actor":{
            "name":"system",
            "id":"3",
            "type":"0"
          },
          "timestamp": 1517297949312,
          "object":{
            "type":"agent",
            "name":"hellboy",
            "id":"73",
            "workspace_display_id":2
          },
          "content": {
            "type": "agent",
            "properties": {
              "actor": {
                "name": "system"
              },
              "name": "hellboy",
              "logo_id":2,
              "scoreboard_level":nil,
              "email": "hellboy@gmail.com",
              "user_id": new_user.id,
              "occasional":false,
              "workspace_name":"IT",
              "workspace_logo":nil,
              "logo_icon": 'ws-icon-2',
              "workspace_display_id":2,
              "id":73,
              "ip_address": "127.0.0.1",
              "created_at":"2023-02-24T05:19:09-05:00",
              "updated_at":"2023-02-24T05:19:09-05:00"
            },
            "changes":{
              "groups":{
                "add":[
                  {
                    "id":121,
                    "name":"Facilities - Workplace Services Team",
                    "leader":false,
                    "observer":false
                  }
                ]
              }
            }
          },
          "action": "update"
        }
      allow_any_instance_of(AuditLog::Transformers::Base).to receive(:transform_description).and_return({})
      dummy_entry_content_properties = dummy_entry[:content][:properties]
      value = klass.new(dummy_entry, { workspace_logo: { dummy_entry_content_properties[:workspace_display_id] => { logo_icon: dummy_entry_content_properties[:logo_icon], logo_id: dummy_entry_content_properties[:logo_id] } } }).transform
      expect(value[:workspace][:workspace_name]).to eq(dummy_entry[:content][:properties][:workspace_name])
      expect(value[:workspace][:logo_icon]).to eq(dummy_entry[:content][:properties][:logo_icon])
    end

    it "if leader is true and roles are present" do

      hypertrail_response = mock_workspace_privilege_response('create', nil, 2, 'leader')
      transformed = klass.new(hypertrail_response[:data]).transform[:changes]
      sec_val = transformed.second
      transformed = [transformed.first.sub(" role " , "")]
      transformed.append(sec_val)
      expect(transformed.first).to eq("<span class = \"role-scope-change\">" + I18n.t("audit_log.workspace.create.agent_with_role", agent_name: 'hellboy', email: 'hellboy@gmail.com', workspace_name: 'IT', roles: "IT Agent<span class = 'no-bold'> (role) </span>across all groups in the service desk ").chomp("role") + "</span>")
      expect(transformed.join).to include(I18n.t("audit_log.workspace.create.admin", agent_name: 'hellboy', email: 'hellboy@gmail.com').chomp("role"))
    end

    it "Add a role to agent account level in workspace" do

      hypertrail_response = mock_workspace_privilege_response('update', 'add_role_account_level', 2)
      transformed = klass.new(hypertrail_response[:data]).transform[:changes]
      expect(transformed.first).to eq("<span class = \"role-scope-change\">" + I18n.t("audit_log.workspace.update.agent_role_association", agent_name: 'hellboy', email: 'hellboy@gmail.com', roles: "Workspace Admin<span class = 'no-bold'> (role) </span>across all groups in the service desk ").chomp("role") + "</span>")
    end

    it "Add a role to agent account level in workspace" do

      hypertrail_response = mock_workspace_privilege_response('update', 'add_role_account_level', 2)
      hypertrail_response[:data][:content][:properties][:workspace][:name] = 'Global'
      transformed = klass.new(hypertrail_response[:data]).transform[:changes]
      expect(transformed.first).to eq("<span class = \"role-scope-change\">" + I18n.t("audit_log.workspace.update.agent_role_association", agent_name: 'hellboy', email: 'hellboy@gmail.com', roles: "Workspace Admin<span class = 'no-bold'> (role) </span>").chomp("role") + "</span>")
    end

    it "Add a role to agent with group id in workspace" do
      hypertrail_response = mock_workspace_privilege_response('update', 'add_role_with_groups', 2)
      transformed = klass.new(hypertrail_response[:data]).transform[:changes]
      expect(transformed.first).to eq("<span class = \"role-scope-change\">" + I18n.t("audit_log.workspace.update.agent_role_association", agent_name: 'hellboy', email: 'hellboy@gmail.com', roles: "IT Agent<span class = 'no-bold'> (role) </span>in the groups (deleted group)").chomp("role") + "</span>")
    end

    it "Remove a role to agent with group id in workspace" do
      hypertrail_response = mock_workspace_privilege_response('update', 'remove_role_with_groups', 2)
      transformed = klass.new(hypertrail_response[:data]).transform[:changes]
      expect(transformed.first).to eq("<span class = \"role-scope-change\">" + I18n.t("audit_log.workspace.update.agent_role_disassociation", agent_name: 'hellboy', email: 'hellboy@gmail.com', roles: "Change Manager<span class = 'no-bold'> (role) </span>in the groups (deleted group)").chomp("role") + "</span>")
    end

    it "Remove a role to agent with different group id in workspace" do

      hypertrail_response = mock_workspace_privilege_response('update', 'remove_role_with_differentgroups', 2)
      transformed = klass.new(hypertrail_response[:data]).transform[:changes]
      expect(transformed.first).to eq("<span class = \"role-scope-change\">" + I18n.t("audit_log.workspace.update.agent_role_disassociation", agent_name: 'hellboy', email: 'hellboy@gmail.com', roles: "Change Manager<span class = 'no-bold'> (role) </span>in the groups (deleted group)").chomp("role") + "</span>")
    end

    it "Remove a role to agent account level in workspace" do

      hypertrail_response = mock_workspace_privilege_response('update', 'remove_role_account_level', 2)
      transformed = klass.new(hypertrail_response[:data]).transform[:changes]
      expect(transformed.first).to eq("<span class = \"role-scope-change\">" + I18n.t("audit_log.workspace.update.agent_role_disassociation", agent_name: 'hellboy', email: 'hellboy@gmail.com', roles: "Workspace Admin<span class = 'no-bold'> (role) </span>across all groups in the service desk ").chomp("role") + "</span>")
    end

    it "Remove a role to agent account level in workspace" do

      hypertrail_response = mock_workspace_privilege_response('update', 'remove_role_account_level', 2)
      hypertrail_response[:data][:content][:properties][:workspace][:name] = 'Global'
      transformed = klass.new(hypertrail_response[:data]).transform[:changes]
      expect(transformed.first).to eq("<span class = \"role-scope-change\">" + I18n.t("audit_log.workspace.update.agent_role_disassociation", agent_name: 'hellboy', email: 'hellboy@gmail.com', roles: "Workspace Admin<span class = 'no-bold'> (role) </span>").chomp("role") + "</span>")
    end

    it "Remove a role and Add a role in workspace with groups" do
      hypertrail_response = mock_workspace_privilege_response('update', 'add_and_remove_roles_with_groups', 2)
      transformed = klass.new(hypertrail_response[:data]).transform[:changes]
      expect(transformed.join).to include("<span class = \"role-scope-change\">" + I18n.t("audit_log.workspace.update.agent_role_disassociation", agent_name: 'hellboy', email: 'hellboy@gmail.com', roles: "IT Agent<span class = 'no-bold'> (role) </span>in the groups (deleted group)").chomp("role") + "</span>")
      expect(transformed.join).to include("<span class = \"role-scope-change\">" + I18n.t("audit_log.workspace.update.agent_role_association", agent_name: 'hellboy', email: 'hellboy@gmail.com', roles: "IT Supervisor<span class = 'no-bold'> (role) </span>in the groups (deleted group)").chomp("role") + "</span>")
    end

    it "Remove a role and Add a role in workspace with differentgroups" do

      hypertrail_response = mock_workspace_privilege_response('update', 'add_and_remove_roles_with_differentgroups', 2)
      transformed = klass.new(hypertrail_response[:data]).transform[:changes]
      expect(transformed.join).to include("<span class = \"role-scope-change\">" + I18n.t("audit_log.workspace.update.agent_role_disassociation", agent_name: 'hellboy', email: 'hellboy@gmail.com', roles: "IT Agent<span class = 'no-bold'> (role) </span>in the groups (deleted group)").chomp("role") + "</span>")
      expect(transformed.join).to include("<span class = \"role-scope-change\">" + I18n.t("audit_log.workspace.update.agent_role_association", agent_name: 'hellboy', email: 'hellboy@gmail.com', roles: "IT Supervisor<span class = 'no-bold'> (role) </span>in the groups (deleted group)").chomp("role") + "</span>")
    end

    context "skill changes" do
      let(:skill1) { @account.skills.create!(intent: 'issue', entities: 'ruby, programming, development', name: 'Ruby Programming') }
      let(:skill2) { @account.skills.create!(intent: 'issue', entities: 'database, sql, management', name: 'Database Management') }
      let(:skill3) { @account.skills.create!(intent: 'issue', entities: 'customer, support, help', name: 'Customer Support') }

      before(:each) do
        skill1.save!
        skill2.save!
        skill3.save!
      end

      it "transforms skills_added with single skill" do
        associated_object = { skill_ids: [skill1.id], proficiency: 2 }
        hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'skills_added', associated_object: associated_object })
        hypertrail_response[:data].map do |entry|
          transformed = klass.new(entry).transform[:changes]
          expect(transformed.size).to be(1)
          expect(transformed.first).to eq(I18n.t("audit_log.agent.description_audit_enhanced.skill_associated", skill_name: skill1.name, proficiency: "Intermediate"))
        end
      end

      it "transforms skills_added with multiple skills" do
        associated_object = { skill_ids: [skill1.id, skill2.id, skill3.id], proficiency: 2 }
        hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'skills_added', associated_object: associated_object })
        hypertrail_response[:data].map do |entry|
          transformed = klass.new(entry).transform[:changes]
          expect(transformed.size).to be(2)
          expect(transformed.first).to eq(I18n.t("audit_log.agent.description_audit_enhanced.skill_associated_bulk", skill_count: 3))
          expect(transformed.last).to eq(I18n.t("audit_log.agent.description_audit_enhanced.skills_name_with_proficiency",
            proficiency: "Intermediate", count: 3, skill_names: "#{skill1.name}<br>#{skill2.name}<br>#{skill3.name}"))
        end
      end

      it "transforms skills_removed with single skill" do
        associated_object = { skill_ids: [skill2.id], proficiency: 3 }
        hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'skills_removed', associated_object: associated_object })
        hypertrail_response[:data].map do |entry|
          transformed = klass.new(entry).transform[:changes]
          expect(transformed.size).to be(1)
          expect(transformed.first).to eq(I18n.t("audit_log.agent.description_audit_enhanced.skill_dissociated", skill_name: skill2.name, proficiency: "Expert"))
        end
      end

      it "transforms skills_removed with multiple skills" do
        associated_object = { skill_ids: [skill1.id, skill3.id], proficiency: 1 }
        hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'skills_removed', associated_object: associated_object })
        hypertrail_response[:data].map do |entry|
          transformed = klass.new(entry).transform[:changes]
          expect(transformed.size).to be(2)
          expect(transformed.first).to eq(I18n.t("audit_log.agent.description_audit_enhanced.skill_dissociated_bulk", skill_count: 2))
          expect(transformed.last).to eq(I18n.t("audit_log.agent.description_audit_enhanced.skills_name_with_proficiency",
            proficiency: "Beginner", count: 2, skill_names: "#{skill1.name}<br>#{skill3.name}"))
        end
      end

      it "transforms skills_enabled with single skill" do
        associated_object = { skill_ids: [skill3.id], proficiency: 2 }
        hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'skills_enabled', associated_object: associated_object })
        hypertrail_response[:data].map do |entry|
          transformed = klass.new(entry).transform[:changes]
          expect(transformed.size).to be(1)
          expect(transformed.first).to eq(I18n.t("audit_log.agent.description_audit_enhanced.skill_enabled", skill_name: skill3.name, proficiency: "Intermediate"))
        end
      end

      it "transforms skills_enabled with multiple skills" do
        associated_object = { skill_ids: [skill1.id, skill2.id], proficiency: 3 }
        hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'skills_enabled', associated_object: associated_object })
        hypertrail_response[:data].map do |entry|
          transformed = klass.new(entry).transform[:changes]
          expect(transformed.size).to be(2)
          expect(transformed.first).to eq(I18n.t("audit_log.agent.description_audit_enhanced.skill_enabled_bulk", skill_count: 2))
          expect(transformed.last).to eq(I18n.t("audit_log.agent.description_audit_enhanced.skills_name_with_proficiency",
            proficiency: "Expert", count: 2, skill_names: "#{skill1.name}<br>#{skill2.name}"))
        end
      end

      it "transforms skills_disabled with single skill" do
        associated_object = { skill_ids: [skill1.id], proficiency: 2 }
        hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'skills_disabled', associated_object: associated_object })
        hypertrail_response[:data].map do |entry|
          transformed = klass.new(entry).transform[:changes]
          expect(transformed.size).to be(1)
          expect(transformed.first).to eq(I18n.t("audit_log.agent.description_audit_enhanced.skill_disabled", skill_name: skill1.name, proficiency: "Intermediate"))
        end
      end

      it "transforms skills_disabled with multiple skills" do
        associated_object = { skill_ids: [skill2.id, skill3.id], proficiency: 3 }
        hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'skills_disabled', associated_object: associated_object })
        hypertrail_response[:data].map do |entry|
          transformed = klass.new(entry).transform[:changes]
          expect(transformed.size).to be(2)
          expect(transformed.first).to eq(I18n.t("audit_log.agent.description_audit_enhanced.skill_disabled_bulk", skill_count: 2))
          expect(transformed.last).to eq(I18n.t("audit_log.agent.description_audit_enhanced.skills_name_with_proficiency",
            proficiency: "Expert", count: 2, skill_names: "#{skill2.name}<br>#{skill3.name}"))
        end
      end

      it "transforms skills_disabled with zero skills" do
        associated_object = { skill_ids: [], proficiency: 3 }
        hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'skills_disabled', associated_object: associated_object })
        hypertrail_response[:data].map do |entry|
          transformed = klass.new(entry).transform
          expect(transformed).to be_nil
        end
      end

      it "creates realistic skill like macbook issue example" do
        macbook_skill = @account.skills.create!(
          intent: 'issue',
          entities: 'macbook, window, laptop',
          name: 'Issue | password, macbook, window, laptop'
        )
        allow(SkillCore::Services::PublicInterface).to receive(:load_skills).and_return([{ id: macbook_skill.id, name: macbook_skill.name }])
        associated_object = { skill_ids: [macbook_skill.id], proficiency: 3 }
        hypertrail_response = mock_agent_response(agents_proxy, 'update', { update: 'skills_added', associated_object: associated_object })
        hypertrail_response[:data].map do |entry|
          transformed = klass.new(entry).transform[:changes]
          expect(transformed.size).to be(1)
          expect(transformed.first).to eq(I18n.t("audit_log.agent.description_audit_enhanced.skill_associated", skill_name: macbook_skill.name, proficiency: "Expert"))
        end
      end
    end

  end
end
