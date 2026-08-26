# frozen_string_literal: true
require "#{ROOT}/lib/service_objects/agent/module_permissions_builder"

RSpec.describe ServiceObjects::Agent::ModulePermissionsBuilder, type: :unit do
  let(:account)    { instance_double('Account') }
  let(:user)       { instance_double('User', account: account) }
  let(:agent)      { instance_double('Agent', user: user, account: account) }
  let(:workspace1) { double('Workspace', account: account, display_id: 100, name: 'IT Workspace', category_name: 'it', state: 1) }
  let(:workspace2) { double('Workspace', account: account, display_id: 101, name: 'Global Workspace', category_name: 'Global', state: 1, template_type: 'global') }

  let(:ws_privilege1) { instance_double('WorkspacePrivilege', user: user, workspace: workspace1, privileges_adv: { res: '0' }) }
  let(:ws_privilege2) { instance_double('WorkspacePrivilege', user: user, workspace: workspace2, privileges_adv: { res: '0' }) }

  let(:modules) { [:ticket] }
  let(:privilege_type) { :view }
  let(:service) { described_class.new(agent: agent, modules: modules, privilege_type: privilege_type) }

  let(:group_relation) { instance_double('ActiveRecord::Relation', pluck: [1, 2, 3]) }

  before do
    stub_const("CommonConstants::VIEW_PRIVILEGE_MAPPING", {
      ticket: 'view_tickets',
      change: 'view_changes',
      problem: 'view_problems'
    })
    # EDIT_PRIVILEGE_MAPPING is now a local constant in the class, so we stub it there
    stub_const("ServiceObjects::Agent::ModulePermissionsBuilder::EDIT_PRIVILEGE_MAPPING", {
      ticket: :edit_ticket_properties,
      change: :edit_changes,
      problem: :edit_problems
    })
    allow(agent).to receive(:observer_group_ids_from_cache).and_return([])

    allow(agent).to receive_message_chain(:workspace_privileges, :non_global, :exclude_archived_workspace, :includes).and_return([ws_privilege1])

    allow(ws_privilege1).to receive(:workspace).and_return(workspace1)
    allow(ws_privilege1).to receive(:workspace_id).and_return(workspace1.display_id)
    allow(ws_privilege1).to receive(:find_scope).with(:ticket, false, 'view_tickets').and_return(:all)

    allow(user).to receive(:agent_groups_of_workspace).with(workspace1.display_id).and_return(group_relation)
    allow(user).to receive(:has_access?).with('0', 'view_tickets').and_return(true)
    allow(user).to receive(:has_access?).with('0', 'view_problems').and_return(false)
  end

  describe '#initialize' do
    it 'initializes with agent, modules and privilege_type' do
      expect(service.agent).to eq(agent)
      expect(service.modules).to eq(modules)
      expect(service.privilege_type).to eq(:view)
    end

    it 'defaults to view privilege type when not specified' do
      service_without_privilege = described_class.new(agent: agent, modules: modules)
      expect(service_without_privilege.privilege_type).to eq(:view)
    end

    it 'accepts edit privilege type' do
      edit_service = described_class.new(agent: agent, modules: modules, privilege_type: :edit)
      expect(edit_service.privilege_type).to eq(:edit)
    end
  end

  describe '#call' do
    context 'when agent has workspace privileges' do
      it 'returns workspace permissions with correct structure' do
        result = service.call
        expect(result).to eq(
          100 => {
            workspace_type: 'it',
            module_permissions: {
              ticket: { groups: [1, 2, 3] }
            }
          }
        )
      end
    end

    context 'when modules array is empty' do
      let(:modules) { [] }

      it 'returns empty result when no modules specified' do
        result = service.call
        expect(result).to eq({})
      end
    end

    context 'when agent has no access to any modules' do
      it 'excludes workspace entirely when no module access' do
        allow(ws_privilege1).to receive(:find_scope).with(:ticket, false, 'view_tickets').and_return(nil)

        result = service.call
        expect(result).to eq({})
      end
    end

    context 'when agent has access to some modules but not others' do
      let(:modules) { [:ticket, :change, :problem] }

      it 'only includes modules with access' do
        allow(ws_privilege1).to receive(:find_scope).with(:ticket, false, 'view_tickets').and_return(:all)
        allow(ws_privilege1).to receive(:find_scope).with(:change, false, 'view_changes').and_return(nil)
        allow(ws_privilege1).to receive(:find_scope).with(:problem, false, 'view_problems').and_return(:spec_group)

        allow(user).to receive(:privileged_groups).with('view_tickets', ws_privilege1.privileges_adv, workspace1.display_id).and_return([1, 2])
        allow(user).to receive(:privileged_groups).with('view_problems', ws_privilege1.privileges_adv, workspace1.display_id).and_return([4, 5])
        allow(user).to receive(:privileged_groups).with('view_changes', ws_privilege1.privileges_adv, workspace1.display_id).and_return([])

        result = service.call
        expect(result[workspace1.display_id][:module_permissions]).to eq({
          ticket: { groups: [1, 2, 3] },
          problem: { groups: [4, 5] }
        })
        expect(result[workspace1.display_id][:module_permissions]).not_to have_key(:change)
      end
    end

    context 'when using edit privilege type' do
      let(:privilege_type) { :edit }

      it 'uses edit privileges for scope checking' do
        allow(ws_privilege1).to receive(:find_scope).with(:ticket, false, :edit_ticket_properties).and_return(:all)
        allow(user).to receive(:agent_groups_of_workspace).with(workspace1.display_id).and_return(group_relation)
        allow(agent).to receive(:observer_group_ids_from_cache).and_return([])

        result = service.call
        expect(result[workspace1.display_id][:module_permissions][:ticket][:groups]).to eq([1, 2, 3])
      end

      it 'excludes workspace when no edit privileges' do
        allow(ws_privilege1).to receive(:find_scope).with(:ticket, false, :edit_ticket_properties).and_return(nil)

        result = service.call
        expect(result).to eq({})
      end
    end
  end

  describe '#module_specific_member_groups' do
    let(:privilege) { ws_privilege1 }
    let(:mod) { :ticket }

    it 'handles :all scope excluding observer groups' do
      allow(user).to receive(:agent_groups_of_workspace).with(workspace1.display_id)
                        .and_return(instance_double('ActiveRecord::Relation', pluck: [1, 2, 3, 4]))
      allow(agent).to receive(:observer_group_ids_from_cache).and_return([2, 4])

      expect(service.send(:module_specific_member_groups, privilege, mod, :all)).to eq([1, 3])
    end

    it 'handles :group scope' do
      allow(user).to receive(:agent_groups_of_workspace).with(workspace1.display_id).and_return(group_relation)
      allow(agent).to receive(:observer_group_ids_from_cache).and_return([2])

      expect(service.send(:module_specific_member_groups, privilege, mod, :group)).to eq([1, 3])
    end

    it 'handles :assigned scope' do
      allow(user).to receive(:agent_groups_of_workspace).with(workspace1.display_id).and_return(group_relation)
      allow(agent).to receive(:observer_group_ids_from_cache).and_return([2])

      expect(service.send(:module_specific_member_groups, privilege, mod, :assigned)).to eq([1, 3])
    end

    it 'handles :spec_group scope' do
      allow(user).to receive(:privileged_groups).with('view_tickets', privilege.privileges_adv, workspace1.display_id).and_return([1, 2, 3])
      allow(agent).to receive(:observer_group_ids_from_cache).and_return([2])

      expect(service.send(:module_specific_member_groups, privilege, mod, :spec_group)).to eq([1, 3])
    end

    it 'returns empty array for nil or unknown scope' do
      expect(service.send(:module_specific_member_groups, privilege, mod, nil)).to eq([])
      expect(service.send(:module_specific_member_groups, privilege, mod, :unknown)).to eq([])
    end
  end

  describe '#permitted_groups_in_workspace' do
    let(:privilege) { ws_privilege1 }

    it 'calls privileged_groups with correct mapping' do
      expect(user).to receive(:privileged_groups).with('view_tickets', privilege.privileges_adv, workspace1.display_id).and_return([1, 2])
      service.send(:permitted_groups_in_workspace, :ticket, privilege)
    end

    it 'handles missing mapping' do
      allow(CommonConstants).to receive(:VIEW_PRIVILEGE_MAPPING).and_return({})
      expect(user).to receive(:privileged_groups).with(nil, privilege.privileges_adv, workspace1.display_id).and_return([])
      service.send(:permitted_groups_in_workspace, :invalid_module, privilege)
    end
  end

  describe '#all_accessible_groups_in_workspace' do
    it 'returns group ids from relation' do
      expect(user).to receive(:agent_groups_of_workspace).with(workspace1.display_id).and_return(group_relation)
      expect(service.send(:all_accessible_groups_in_workspace, workspace1.display_id)).to eq([1, 2, 3])
    end
  end

  describe '#observer_group_ids' do
    it 'caches the observer ids' do
      expect(agent).to receive(:observer_group_ids_from_cache).once.and_return([1, 2, 3])
      2.times { expect(service.send(:observer_group_ids)).to eq([1, 2, 3]) }
    end

    it 'returns empty array when none' do
      allow(agent).to receive(:observer_group_ids_from_cache).and_return([])
      expect(service.send(:observer_group_ids)).to eq([])
    end
  end

  describe '#non_global_workspace_privileges' do
    it 'returns chained relation' do
      expect(service.send(:non_global_workspace_privileges)).to eq([ws_privilege1])
    end
  end

  describe '#module_permissions_for_workspace' do
    it 'builds permissions for each module with access' do
      allow(ws_privilege1).to receive(:find_scope).with(:ticket, false, 'view_tickets').and_return(:all)
      allow(user).to receive(:agent_groups_of_workspace).with(workspace1.display_id).and_return(group_relation)
      allow(agent).to receive(:observer_group_ids_from_cache).and_return([])

      result = service.send(:module_permissions_for_workspace, ws_privilege1)
      expect(result[:ticket][:groups]).to eq([1, 2, 3])
    end

    it 'excludes modules with nil scope' do
      allow(ws_privilege1).to receive(:find_scope).with(:ticket, false, 'view_tickets').and_return(nil)

      result = service.send(:module_permissions_for_workspace, ws_privilege1)
      expect(result).to eq({})
    end

    it 'returns {} when modules empty' do
      empty_service = described_class.new(agent: agent, modules: [], privilege_type: :view)
      expect(empty_service.send(:module_permissions_for_workspace, ws_privilege1)).to eq({})
    end

    context 'when multiple modules' do
      let(:modules) { [:ticket, :change] }

      it 'only includes modules with access(scope present)' do
        allow(ws_privilege1).to receive(:find_scope).with(:ticket, false, 'view_tickets').and_return(:all)
        allow(ws_privilege1).to receive(:find_scope).with(:change, false, 'view_changes').and_return(nil)
        allow(user).to receive(:agent_groups_of_workspace).with(workspace1.display_id).and_return(instance_double('ActiveRecord::Relation', pluck: [1, 2]))
        allow(agent).to receive(:observer_group_ids_from_cache).and_return([])

        result = service.send(:module_permissions_for_workspace, ws_privilege1)
        expect(result).to eq({ ticket: { groups: [1, 2] } })
        expect(result).not_to have_key(:change)
      end
    end
  end

  describe '#get_privilege_for_module' do
    it 'returns view privilege when privilege_type is :view' do
      view_service = described_class.new(agent: agent, modules: [:ticket], privilege_type: :view)
      expect(view_service.send(:get_privilege_for_module, :ticket)).to eq('view_tickets')
    end

    it 'returns edit privilege when privilege_type is :edit' do
      edit_service = described_class.new(agent: agent, modules: [:ticket], privilege_type: :edit)
      expect(edit_service.send(:get_privilege_for_module, :ticket)).to eq(:edit_ticket_properties)
    end

    it 'defaults to view privilege for unknown privilege_type' do
      unknown_service = described_class.new(agent: agent, modules: [:ticket], privilege_type: :unknown)
      expect(unknown_service.send(:get_privilege_for_module, :ticket)).to eq('view_tickets')
    end

    it 'defaults to view privilege for nil privilege_type' do
      nil_service = described_class.new(agent: agent, modules: [:ticket], privilege_type: nil)
      expect(nil_service.send(:get_privilege_for_module, :ticket)).to eq('view_tickets')
    end

    it 'defaults to view privilege for string privilege_type' do
      string_service = described_class.new(agent: agent, modules: [:ticket], privilege_type: 'other')
      expect(string_service.send(:get_privilege_for_module, :ticket)).to eq('view_tickets')
    end
  end
end
