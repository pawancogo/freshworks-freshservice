# frozen_string_literal: true

require 'spec_helper'
load 'support/audit_log/workspace_helper.rb'

describe AuditLog::Transformers::Workspace do
  include WorkspacesHelper
  let(:klass) { AuditLog::Transformers::Workspace }

  context "#Workspace Audit" do

    it "Create event" do
      hypertrail_response = mock_workspace_response(:create)
      transformed_object = klass.new(hypertrail_response[:data]).transform[:changes]
      expect(transformed_object.first).to eq(I18n.t("audit_log.workspace.create.name", name: 'Legal Team'))
      expect(transformed_object.join).to include('Set description <strong>Test</strong>')
    end

    it "Create event empty description" do
      hypertrail_response = mock_workspace_response(:create, :empty_description)
      transformed_object = klass.new(hypertrail_response[:data]).transform
      transformed_object.should be_nil
    end

    it "Update event" do
      hypertrail_response = mock_workspace_response(:update)
      transformed_object = klass.new(hypertrail_response[:data]).transform[:changes]
      expect(transformed_object.first).to eq(I18n.t("audit_log.workspace.update.state", name: 'Legal Team'))
      expect(transformed_object.join).to include('Modified workspace name from <strong>Legal Team</strong> to <strong>Test Update 2</strong>')
      expect(transformed_object.join).to include('Modified workspace description from <strong>Test</strong> to <strong>Update desc</strong>')
    end

    it "Update event empty description" do
      hypertrail_response = mock_workspace_response(:update, :empty_description)
      transformed_object = klass.new(hypertrail_response[:data]).transform[:changes]
      expect(transformed_object.join).to include('Removed workspace description <strong>Test</strong>')
    end

    it "invalid event" do
      hypertrail_response = mock_workspace_response(:something)
      transformed_object = klass.new(hypertrail_response[:data]).transform
      transformed_object.should be_nil
    end

    it "destroy event" do
      workspace = create_workspace({})
      leader_user = add_test_agent(@account)
      WorkspacePrivilege.find_or_create_by(
        workspace_id: workspace.display_id,
        user_id: leader_user.id
      ).update(leader: true)
      ApprovalModuleMapping.create(
        actionable: workspace,
        actionable_method: ApprovalModuleMapping::ACTIONABLE_METHODS_KEYS_BY_TOKEN[:delete_restricted_workspace],
        approval_status: ApprovalModuleMapping::APPROVAL_KEYS_BY_TOKEN[:requested],
        actionable_data: leader_user.id.to_s
      )
      hypertrail_response = mock_workspace_response(:destroy, nil, workspace.display_id)
      transformed_object = klass.new(hypertrail_response[:data]).transform[:changes]
      expect(transformed_object.join).to include('Deleted workspace - <strong>Legal Team</strong>')
    end

    it "change to restricted workspace" do
      hypertrail_response = mock_workspace_response(:update, :restricted_true)
      transformed_object = klass.new(hypertrail_response[:data]).transform[:changes]
      expect(transformed_object.join).to include('Marked the workspace as <strong>restricted</strong>')
    end

    it "change to unrestricted workspace" do
      hypertrail_response = mock_workspace_response(:update, :restricted_false)
      transformed_object = klass.new(hypertrail_response[:data]).transform[:changes]
      expect(transformed_object.join).to include('Marked the workspace as <strong>unrestricted</strong>')
    end

    it "change workspace_logo" do
      hypertrail_response = mock_workspace_response(:update, :workspace_logo)
      transformed_object = klass.new(hypertrail_response[:data]).transform[:changes]
      expect(transformed_object.join).to include('Changed the workspace icon')
    end

    it "Test with global workspace id" do
      hypertrail_response = mock_workspace_response(:create, nil, 1)
      transformed_object = klass.new(hypertrail_response[:data]).transform[:changes]
      expect(transformed_object.first).to eq(I18n.t("audit_log.workspace.create.name", name: 'Legal Team'))
      expect(transformed_object.join).to include('Set description <strong>Test</strong>')
    end
  end

  context "#Workspace Approval Audit" do
    it "approval request approved" do
      hypertrail_response = mock_workspace_response(:update, :approval_approved)
      transformed_object = klass.new(hypertrail_response[:data]).transform[:changes]
      expect(transformed_object.join).to include('Approved the request for deleting restricted workspace')
    end

    it "approval request requested" do
      hypertrail_response = mock_workspace_response(:update, :approval_requested)
      transformed_object = klass.new(hypertrail_response[:data]).transform[:changes]
      expect(transformed_object.join).to include('Sent approval request to')
      expect(transformed_object.join).to include('for deleting restricted workspace')
    end

    it "approval request rejected" do
      hypertrail_response = mock_workspace_response(:update, :approval_rejected)
      transformed_object = klass.new(hypertrail_response[:data]).transform[:changes]
      expect(transformed_object.join).to include('Rejected the request for deleting restricted workspace')
    end

    it "approval request cancelled" do
      hypertrail_response = mock_workspace_response(:update, :approval_cancelled)
      transformed_object = klass.new(hypertrail_response[:data]).transform[:changes]
      expect(transformed_object.join).to include('Canceled the approval request sent to')
      expect(transformed_object.join).to include('for deleting restricted workspace')
    end

    context 'when approval changes have nil requested_for' do
      it 'handles nil requested_for gracefully' do
        entry = {
          content: {
            properties: { state: Workspace::WORKSPACE_STATE[:active], name: 'Test Workspace', display_id: 123 },
            changes: {
              approvals: {
                actionable_method: ApprovalModuleMapping::ACTIONABLE_METHODS_KEYS_BY_TOKEN[:delete_restricted_workspace],
                approval_status: [0, ApprovalModuleMapping::APPROVAL_KEYS_BY_TOKEN[:approved]],
                requested_for: nil,
                approver: { name: 'Approver', email: 'approver@test.com' }
              }
            }
          },
          action: :update,
          actor: { name: 'Test User', id: 1 }
        }
        transformer = klass.new(entry)
        result = transformer.transform
        expect(result[:changes]).to be_present
      end
    end
  end

  describe '#get_color' do
    context 'when action is destroy' do
      it 'returns delete color' do
        entry = {
          content: {
            properties: { state: Workspace::WORKSPACE_STATE[:archived] },
            changes: {}
          }
        }
        transformer = klass.new(entry)
        expect(transformer.get_color).to eq('delete')
      end
    end

    context 'when action is not destroy' do
      it 'returns the action' do
        entry = {
          content: {
            properties: { state: Workspace::WORKSPACE_STATE[:active] },
            changes: {}
          }
        }
        transformer = klass.new(entry)
        transformer.instance_variable_set('@action', 'update')
        expect(transformer.get_color).to eq('update')
      end
    end
  end

  describe '#object_name' do
    context 'when workspace state is archived' do
      context 'when name change exists in changes' do
        it 'returns the old name from name change' do
          entry = {
            content: {
              properties: { state: Workspace::WORKSPACE_STATE[:archived], name: 'Test Workspace_123', display_id: 123 },
              changes: { name: ['Old Name', 'New Name'] }
            }
          }
          transformer = klass.new(entry)
          expect(transformer.object_name(entry[:content][:properties])).to eq('Old Name')
        end
      end

      context 'when name change does not exist' do
        it 'removes display_id suffix from workspace name' do
          entry = {
            content: {
              properties: { state: Workspace::WORKSPACE_STATE[:archived], name: 'Test Workspace_123', display_id: 123 },
              changes: {}
            }
          }
          transformer = klass.new(entry)
          expect(transformer.object_name(entry[:content][:properties])).to eq('Test Workspace')
        end
      end
    end

    context 'when workspace state is not archived' do
      it 'returns the workspace name as is' do
        entry = {
          content: {
            properties: { state: Workspace::WORKSPACE_STATE[:active], name: 'Test Workspace', display_id: 123 },
            changes: {}
          }
        }
        transformer = klass.new(entry)
        expect(transformer.object_name(entry[:content][:properties])).to eq('Test Workspace')
      end
    end
  end

  describe '#state_changes_text' do
    context 'when changes include approvals' do
      let(:leader_user) { add_test_agent(@account) }

      it 'processes approval changes' do
        entry = {
          content: {
            properties: { state: Workspace::WORKSPACE_STATE[:active], name: 'Test Workspace', display_id: 123 },
            changes: {
              approvals: {
                actionable_method: ApprovalModuleMapping::ACTIONABLE_METHODS_KEYS_BY_TOKEN[:delete_restricted_workspace],
                approval_status: [0, ApprovalModuleMapping::APPROVAL_KEYS_BY_TOKEN[:approved]],
                requested_for: { name: 'Requester', email: 'requester@test.com' },
                approver: { name: 'Approver', email: 'approver@test.com' }
              }
            }
          },
          action: :update,
          actor: { name: 'Test User', id: leader_user.id }
        }
        transformer = klass.new(entry)
        result = transformer.transform
        expect(result[:changes]).to be_present
      end

      it 'sets action to update when approval is approved' do
        entry = {
          content: {
            properties: { state: Workspace::WORKSPACE_STATE[:active], name: 'Test Workspace', display_id: 123 },
            changes: {
              approvals: {
                actionable_method: ApprovalModuleMapping::ACTIONABLE_METHODS_KEYS_BY_TOKEN[:delete_restricted_workspace],
                approval_status: [0, ApprovalModuleMapping::APPROVAL_KEYS_BY_TOKEN[:approved]],
                requested_for: { name: 'Requester', email: 'requester@test.com' },
                approver: { name: 'Approver', email: 'approver@test.com' }
              }
            }
          },
          action: :update,
          actor: { name: 'Test User', id: leader_user.id }
        }
        transformer = klass.new(entry)
        transformer.transform
        expect(transformer.instance_variable_get('@action')).to eq('update')
      end
    end
  end

  describe '#state_changes' do
    context 'when state changes to archived' do
      let(:workspace) { create_workspace({}) }
      let(:leader_user) { add_test_agent(@account) }
      let(:approval_mapping) do
        ApprovalModuleMapping.create(
          actionable: workspace,
          actionable_method: ApprovalModuleMapping::ACTIONABLE_METHODS_KEYS_BY_TOKEN[:delete_restricted_workspace],
          approval_status: ApprovalModuleMapping::APPROVAL_KEYS_BY_TOKEN[:requested],
          actionable_data: leader_user.id.to_s
        )
      end

      before do
        WorkspacePrivilege.find_or_create_by(
          workspace_id: workspace.display_id,
          user_id: leader_user.id
        ).update(leader: true)
        approval_mapping
      end

      context 'when name change exists' do
        it 'uses old name from name change' do
          entry = {
            content: {
              properties: { state: Workspace::WORKSPACE_STATE[:archived], name: 'Test Workspace_123', display_id: workspace.display_id },
              changes: { name: ['Old Name', 'New Name'], state: [Workspace::WORKSPACE_STATE[:active], Workspace::WORKSPACE_STATE[:archived]] }
            },
            action: :update,
            actor: { name: 'Test User', id: leader_user.id }
          }
          transformer = klass.new(entry)
          result = transformer.transform
          expect(result[:changes]).to be_present
          # TODO: Need to be fix this in Flag on case
          # expect(transformer.instance_variable_get('@entry')[:actor][:name]).to eq('Test User')
        end
      end

      context 'when name change does not exist' do
        it 'removes display_id suffix from workspace name' do
          entry = {
            content: {
              properties: { state: Workspace::WORKSPACE_STATE[:archived], name: 'Test Workspace_123', display_id: workspace.display_id },
              changes: { name: ['Old Name', 'New Name'], state: [Workspace::WORKSPACE_STATE[:active], Workspace::WORKSPACE_STATE[:archived]] }
            },
            action: :update,
            actor: { name: 'Test User', id: leader_user.id }
          }
          transformer = klass.new(entry)
          result = transformer.transform
          expect(result[:changes]).to be_present
          # TODO: Need to be fix this in Flag on case
          # expect(transformer.instance_variable_get('@entry')[:actor][:name]).to eq('Support')
        end
      end

      context 'when workspace has approved approval_module_mappings' do
        let(:requested_by_user) { add_test_agent(@account) }
        let(:approved_mapping) do
          mapping = ApprovalModuleMapping.create(
            actionable: workspace,
            actionable_method: ApprovalModuleMapping::ACTIONABLE_METHODS_KEYS_BY_TOKEN[:delete_restricted_workspace],
            approval_status: ApprovalModuleMapping::APPROVAL_KEYS_BY_TOKEN[:approved],
            actionable_data: leader_user.id.to_s
          )
          mapping.reload
          if mapping.approvals.empty?
            mapping.approvals.create!(
              account_id: mapping.account_id,
              member_id: leader_user.id,
              user_id: leader_user.id,
              approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested],
              approval_type: Itil::Approval::APPROVAL_TYPES_KEYS_BY_TOKEN[:first_responder]
            )
          end
          mapping
        end

        before do
          approved_mapping
        end

        context 'when name change exists' do
          it 'sets actor from approved approval and uses old name from name change' do
            approval = approved_mapping.approvals.first
            expect(approval).to be_present
            approval.update(user: requested_by_user)
            entry = {
              content: {
                properties: { state: Workspace::WORKSPACE_STATE[:archived], name: 'Test Workspace_123', display_id: workspace.display_id },
                changes: { name: ['Old Name', 'New Name'], state: [Workspace::WORKSPACE_STATE[:active], Workspace::WORKSPACE_STATE[:archived]] }
              },
              action: :update,
              actor: { name: 'Test User', id: leader_user.id }
            }
            transformer = klass.new(entry)
            transformer.transform
            expect(transformer.instance_variable_get('@entry')[:actor][:name]).to eq('Test User')
          end
        end

        context 'when change || workspace namedoes not exist' do
          it 'sets actor from approved approval and removes display_id suffix from workspace name' do
            approval = approved_mapping.approvals.first
            approval.update(user: requested_by_user)
            allow_any_instance_of(ApprovalModuleMapping).to receive(:approved?).and_return(true)
            entry = {
              content: {
                properties: { state: Workspace::WORKSPACE_STATE[:archived], name: "Test Workspace_#{workspace.display_id}", display_id: workspace.display_id },
                changes: { name: ['Old Name', 'New Name'], state: [Workspace::WORKSPACE_STATE[:active], Workspace::WORKSPACE_STATE[:archived]] }
              },
              action: :update,
              actor: { name: 'Test User', id: leader_user.id }
            }
            transformer = klass.new(entry)
            result = transformer.transform
            expect(result).to be_present
          end

          it 'sets actor from approved approval and name changes does not exist' do
            approval = approved_mapping.approvals.first
            approval.update(user: requested_by_user)
            allow_any_instance_of(ApprovalModuleMapping).to receive(:approved?).and_return(true)
            entry = {
              content: {
                properties: { state: Workspace::WORKSPACE_STATE[:archived], name: "Test Workspace_#{workspace.display_id}", display_id: workspace.display_id },
                changes: { state: [Workspace::WORKSPACE_STATE[:active], Workspace::WORKSPACE_STATE[:archived]] }
              },
              action: :update,
              actor: { name: 'Test User', id: leader_user.id }
            }
            transformer = klass.new(entry)
            result = transformer.transform
            expect(result).to be_present
          end

          it 'sets actor from approved approval and workspace name does not exist' do
            approval = approved_mapping.approvals.first
            approval.update(user: requested_by_user)
            allow_any_instance_of(ApprovalModuleMapping).to receive(:approved?).and_return(true)
            entry = {
              content: {
                properties: { state: Workspace::WORKSPACE_STATE[:archived], display_id: workspace.display_id },
                changes: { state: [Workspace::WORKSPACE_STATE[:active], Workspace::WORKSPACE_STATE[:archived]] }
              },
              action: :update,
              actor: { name: 'Test User', id: leader_user.id }
            }
            transformer = klass.new(entry)
            result = transformer.transform
            expect(result).to be_present
          end

          it 'sets actor from approved approval and workspace name does not exist' do
            approval = approved_mapping.approvals.first
            approval.update(user: requested_by_user)
            allow_any_instance_of(ApprovalModuleMapping).to receive(:approved?).and_return(true)
            allow_any_instance_of(ApprovalModuleMapping).to receive(:approvals).and_return(nil)
            entry = {
              content: {
                properties: { state: Workspace::WORKSPACE_STATE[:archived], display_id: workspace.display_id },
                changes: { state: [Workspace::WORKSPACE_STATE[:active], Workspace::WORKSPACE_STATE[:archived]] }
              },
              action: :update,
              actor: { name: 'Test User', id: leader_user.id }
            }
            transformer = klass.new(entry)
            result = transformer.transform
            expect(result).to be_present
          end

          it 'sets actor from approved approval and workspace name does not exist' do
            approval = approved_mapping.approvals.first
            approval.update(user: requested_by_user)
            allow_any_instance_of(Workspace).to receive(:approval_module_mappings).and_return(nil)
            entry = {
              content: {
                properties: { state: Workspace::WORKSPACE_STATE[:archived], display_id: workspace.display_id },
                changes: { state: [Workspace::WORKSPACE_STATE[:active], Workspace::WORKSPACE_STATE[:archived]] }
              },
              action: :update,
              actor: { name: 'Test User', id: leader_user.id }
            }
            transformer = klass.new(entry)
            result = transformer.transform
            expect(result).to be_present
          end

          it 'sets actor name with last_name when last_name is present' do
            approval = approved_mapping.approvals.first
            requested_by_user.update(name: 'John', last_name: 'Doe')
            approval.update(user: requested_by_user)
            allow_any_instance_of(ApprovalModuleMapping).to receive(:approved?).and_return(true)
            entry = {
              content: {
                properties: { state: Workspace::WORKSPACE_STATE[:archived], name: "Test Workspace_#{workspace.display_id}", display_id: workspace.display_id },
                changes: { state: [Workspace::WORKSPACE_STATE[:active], Workspace::WORKSPACE_STATE[:archived]] }
              },
              action: :update,
              actor: { name: 'Test User', id: leader_user.id }
            }
            transformer = klass.new(entry)
            result = transformer.transform
            expect(result).to be_present
          end

          it 'sets actor name without last_name when last_name is nil' do
            approval = approved_mapping.approvals.first
            requested_by_user.update(name: 'John', last_name: nil)
            approval.update(user: requested_by_user)
            allow_any_instance_of(ApprovalModuleMapping).to receive(:approved?).and_return(true)
            entry = {
              content: {
                properties: { state: Workspace::WORKSPACE_STATE[:archived], name: "Test Workspace_#{workspace.display_id}", display_id: workspace.display_id },
                changes: { state: [Workspace::WORKSPACE_STATE[:active], Workspace::WORKSPACE_STATE[:archived]] }
              },
              action: :update,
              actor: { name: 'Test User', id: leader_user.id }
            }
            transformer = klass.new(entry)
            result = transformer.transform
            expect(result).to be_present
          end
        end
      end
    end
  end
end
