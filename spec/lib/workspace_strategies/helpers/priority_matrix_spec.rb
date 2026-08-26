# frozen_string_literal: true

require 'spec_helper'

describe WorkspaceStrategies::Helpers::PriorityMatrix, type: :unit do
  before_all do
    @global_workspace = Account.current.global_workspace_from_cache
    @workspace = Workspace.primary_workspace
  end

  let(:enabled_priority_matrix) { double('PriorityMatrix', enabled: true) }
  let(:disabled_priority_matrix) { double('PriorityMatrix', enabled: false) }
  let(:enabled_global_priority_matrix) { double('GlobalPriorityMatrix', enabled: true) }
  let(:disabled_global_priority_matrix) { double('GlobalPriorityMatrix', enabled: false) }

  # replaced workspace and global_workspace with the instance variables

  describe '.allowed_keys' do
    it 'returns the allowed keys' do
      expect(described_class.send(:allowed_keys)).to eq(%i[seed_workspace_id seed_enabled_status accessible_workspace? priority_matrix])
    end
  end

  describe '.itsm_priority_matrix' do
    context 'when priority matrix is enabled for the workspace' do
      before { allow(@workspace).to receive(:priority_matrix_values_from_cache).and_return(enabled_priority_matrix) }

      it 'returns the enabled priority matrix for ITSM' do
        expect(described_class.send(:itsm_priority_matrix, @workspace)).to eq(enabled_priority_matrix)
      end
    end

    context 'when priority matrix is not enabled for the workspace' do
      before { allow(@workspace).to receive(:priority_matrix_values_from_cache).and_return(disabled_priority_matrix) }

      it 'returns nil for ITSM' do
        expect(described_class.send(:itsm_priority_matrix, @workspace)).to be_nil
      end
    end
  end

  describe '.msp_priority_matrix' do
    context 'when priority matrix is enabled for the workspace' do
      before { allow(@workspace).to receive(:priority_matrix_values_from_cache).and_return(enabled_priority_matrix) }

      it 'returns the enabled priority matrix for MSP' do
        expect(described_class.send(:msp_priority_matrix, @workspace)).to eq(enabled_priority_matrix)
      end
    end

    context 'when workspace priority disabled and  global priority matrix is enabled' do
      before { allow(@workspace).to receive(:priority_matrix_values_from_cache).and_return(disabled_priority_matrix) }
      before { allow(Account).to receive_message_chain(:current, :global_workspace_from_cache, :priority_matrix_values_from_cache).and_return(enabled_global_priority_matrix) }

      it 'returns the enabled global priority matrix for MSP' do
        expect(described_class.send(:msp_priority_matrix, @workspace)).to eq(enabled_global_priority_matrix)
      end
    end

    context 'when no enabled priority matrix is available in global/client' do
      before { allow(@workspace).to receive(:priority_matrix_values_from_cache).and_return(disabled_priority_matrix) }
      before { allow(Account).to receive_message_chain(:current, :global_workspace_from_cache, :priority_matrix_values_from_cache).and_return(disabled_global_priority_matrix) }

      it 'returns nil for MSP' do
        expect(described_class.send(:msp_priority_matrix, @workspace)).to be_nil
      end
    end
  end
  describe '.itsm_seed_workspace_id' do
    it 'returns the primary workspace display id' do
      expect(described_class.send(:itsm_seed_workspace_id)).to eq(::Workspace.primary_workspace_display_id)
    end
  end

  describe '.msp_seed_workspace_id' do
    it 'returns the global workspace display id' do
      expect(described_class.send(:msp_seed_workspace_id)).to eq(::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
    end
  end

  describe '.itsm_seed_enabled_status' do
    it 'returns true for ITSM seed enabled status' do
      expect(described_class.send(:itsm_seed_enabled_status)).to be true
    end
  end

  describe '.msp_seed_enabled_status' do
    context 'when current workspace is global' do
      before { allow(::Workspace).to receive(:current).and_return(@global_workspace) }

      it 'returns true for MSP seed enabled status' do
        expect(described_class.send(:msp_seed_enabled_status)).to be true
      end
    end

    context 'when current workspace is not global' do
      before { allow(::Workspace).to receive(:current).and_return(@workspace) }

      it 'returns false for MSP seed enabled status' do
        expect(described_class.send(:msp_seed_enabled_status)).to be false
      end
    end
  end

  describe '.itsm_accessible_workspace?' do
    context 'when current workspace is global or nil' do

      it 'returns true for ITSM accessible_workspace? when global' do
        allow(::Workspace).to receive(:current).and_return(@global_workspace)
        expect(described_class.send(:itsm_accessible_workspace?)).to be true
      end

      it 'returns true for ITSM accessible_workspace? when nil' do
        allow(::Workspace).to receive(:current).and_return(nil)
        expect(described_class.send(:itsm_accessible_workspace?)).to be true
      end
    end

    context 'when current workspace is not global' do
      before { allow(::Workspace).to receive(:current).and_return(@workspace) }

      it 'returns false for ITSM restrict workspace access' do
        expect(described_class.send(:itsm_accessible_workspace?)).to be false
      end
    end
  end

  describe '.msp_restrict_workspace_access' do
    context 'when current workspace is nil' do
      before { allow(::Workspace).to receive(:current).and_return(nil) }

      it 'returns true for MSP restrict workspace access' do
        expect(described_class.send(:msp_accessible_workspace?)).to be true
      end
    end

    context 'when current workspace is not nil' do
      before { allow(::Workspace).to receive(:current).and_return(@workspace) }

      it 'returns false for MSP restrict workspace access' do
        expect(described_class.send(:msp_accessible_workspace?)).to be false
      end
    end
  end
end
