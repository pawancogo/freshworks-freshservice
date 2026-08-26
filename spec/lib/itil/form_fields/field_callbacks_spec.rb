# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Itil::FormFields::FieldCallbacks, type: :model do
  # `before_save` / `before_validation` require `ActiveModel::Callbacks` + `define_model_callbacks`.
  let(:includer_klass) do
    name_seq = 0
    lambda {
      name_seq += 1
      klass_name = "FieldCallbacksIncluder#{name_seq}"
      k = Class.new do
        extend ActiveModel::Callbacks
        define_model_callbacks :save, only: [:after, :before, :around]
        define_model_callbacks :validation, only: [:after, :before, :around]
        include ActiveModel::Model
        include ActiveModel::Validations
        include ActiveModel::Validations::Callbacks

        attr_accessor :id, :label, :label_in_portal, :name, :form_id, :workspace_id, :visible, :_parent_form

        include Itil::FormFields::FieldCallbacks

        def ar_module_type
          'Itil::StubField'
        end
      end
      k.define_singleton_method(:name) { klass_name }
      k
    }
  end

  # Class includer with no ar_module_type override (uses concern default)
  let(:includer_without_ar_module_override) do
    Class.new do
      extend ActiveModel::Callbacks
      define_model_callbacks :save, only: [:after, :before, :around]
      define_model_callbacks :validation, only: [:after, :before, :around]
      include ActiveModel::Model
      include ActiveModel::Validations
      include ActiveModel::Validations::Callbacks

      def self.name
        'FieldCallbacksIncluderWithoutAr'
      end

      include Itil::FormFields::FieldCallbacks
    end
  end

  describe 'default #wlm_field? (line 12–14)' do
    it "returns the concern default 'planned_effort' when the host does not override" do
      k = includer_klass.call
      expect(k.new.wlm_field?).to eq('planned_effort')
    end

    it 'allows a subclass to override the default' do
      k = includer_klass.call
      sub = Class.new(k) do
        def wlm_field?
          'custom_wlm'
        end
      end
      expect(sub.new.wlm_field?).to eq('custom_wlm')
    end
  end

  describe '#ar_module_type' do
    it 'raises in the host class when it does not implement ar_module_type (lines 68–70)' do
      expect { includer_without_ar_module_override.new.send(:ar_module_type) }
        .to raise_error(RuntimeError, 'ar_module_type is not defined in subclasses')
    end

    it 'returns the implementation when the host defines ar_module_type' do
      k = includer_klass.call
      expect(k.new.send(:ar_module_type)).to eq('Itil::StubField')
    end
  end

  describe '#attributes_to_sanitize' do
    it 'returns an empty array by default (line 60)' do
      k = includer_klass.call
      expect(k.new.send(:attributes_to_sanitize)).to eq([])
    end
  end

  describe '#strip_label' do
    it 'strips label when present (if branch true) and does not run label_in_portal line when it is blank' do
      k = includer_klass.call
      o = k.new
      o.label = "  a  \n"
      o.label_in_portal = nil
      o.send(:strip_label)
      expect(o.label).to eq('a')
      expect(o.label_in_portal).to be_nil
    end

    it 'does not assign when label is not present (if branch false on label)' do
      k = includer_klass.call
      o = k.new
      o.label = nil
      o.send(:strip_label)
      expect(o.label).to be_nil
    end

    it 'strips label_in_portal when respond_to? and present? (if branch true)' do
      k = includer_klass.call
      o = k.new
      o.label = 'x'
      o.label_in_portal = "  p  \t"
      o.send(:strip_label)
      expect(o.label).to eq('x')
      expect(o.label_in_portal).to eq('p')
    end

    it 'strips both label and label_in_portal when both if conditions are satisfied' do
      k = includer_klass.call
      o = k.new
      o.label = "  left  \n"
      o.label_in_portal = "  right  \t"
      o.send(:strip_label)
      expect(o.label).to eq('left')
      expect(o.label_in_portal).to eq('right')
    end

    it 'skips label_in_portal when label_in_portal is not present' do
      k = includer_klass.call
      o = k.new
      o.label = 'x'
      o.label_in_portal = "   " # present? is false
      o.send(:strip_label)
      expect(o.label).to eq('x')
      expect(o.label_in_portal).to eq("   ") # not reassigned; branch not taken
    end

    it 'skips label_in_portal when the host does not respond to label_in_portal' do
      k = Class.new do
        extend ActiveModel::Callbacks
        define_model_callbacks :save, only: [:after, :before, :around]
        define_model_callbacks :validation, only: [:after, :before, :around]
        include ActiveModel::Model
        include ActiveModel::Validations
        include ActiveModel::Validations::Callbacks
        def self.name
          'FieldCallbacksNoPortal'
        end
        attr_accessor :label
        include Itil::FormFields::FieldCallbacks
        def ar_module_type
          'Itil::StubField'
        end
        # no label_in_portal — second line: respond_to?(:label_in_portal) is false
      end
      o = k.new
      o.label = 'y'
      o.send(:strip_label)
      expect(o.label).to eq('y')
      expect(o).not_to respond_to(:label_in_portal)
    end
  end

  describe '#formserv_writes_enabled?' do
    let(:k) { includer_klass.call }
    let(:instance) { k.new }
    let(:account) { instance_double(Account) }
    let(:config) { double('FormservModuleConfig') } # avoid name clash with rspec

    before { allow(Account).to receive(:current).and_return(account) }

    it 'is true when write_mode_formserv? is true' do
      allow(account).to receive(:formserv_module_configuration_from_cache).with('Itil::StubField').and_return(config)
      allow(config).to receive(:try).with(:write_mode_formserv?).and_return(true)
      expect(instance.send(:formserv_writes_enabled?)).to be true
    end

    it 'is false when config is nil' do
      allow(account).to receive(:formserv_module_configuration_from_cache).with('Itil::StubField').and_return(nil)
      expect(instance.send(:formserv_writes_enabled?)).to be false
    end

    it 'is false when write_mode_formserv? is not truthy' do
      allow(account).to receive(:formserv_module_configuration_from_cache).with('Itil::StubField').and_return(config)
      allow(config).to receive(:try).with(:write_mode_formserv?).and_return(false)
      expect(instance.send(:formserv_writes_enabled?)).to be false
    end
  end

  describe '#workload_config_enabled?' do
    let(:k) { includer_klass.call }
    let(:instance) { k.new }
    let(:account) { instance_double(Account) }
    let(:configs) { double('AccountConfigs') }

    before { allow(Account).to receive(:current).and_return(account) }

    it 'is true when get_wlm_config[:enabled] is true (if branch, line 30)' do
      allow(account).to receive(:get_wlm_config).and_return({ enabled: true })
      expect(instance.send(:workload_config_enabled?)).to be true
    end

    it 'treats missing or nil :enabled in get_wlm_config as not enabled (if branch is false, line 32–35)' do
      allow(account).to receive(:get_wlm_config).and_return({ enabled: nil })
      wlm_config_record = Struct.new(:config).new({ enabled: true })
      allow(account).to receive(:configs).and_return(configs)
      allow(configs).to receive(:find_by)
        .with(config_type: ::Config::TYPES[:workload_management])
        .and_return(wlm_config_record)
      expect(instance.send(:workload_config_enabled?)).to be true
    end

    it 'is true from Config row when get_wlm is false and workload_management config enabled' do
      allow(account).to receive(:get_wlm_config).and_return({ enabled: false })
      wlm_config_record = Struct.new(:config).new({ enabled: true })
      allow(account).to receive(:configs).and_return(configs)
      allow(configs).to receive(:find_by)
        .with(config_type: ::Config::TYPES[:workload_management])
        .and_return(wlm_config_record)
      expect(instance.send(:workload_config_enabled?)).to be true
    end

    it 'is false when get_wlm is false and no Config row' do
      allow(account).to receive(:get_wlm_config).and_return({ enabled: false })
      allow(account).to receive(:configs).and_return(configs)
      allow(configs).to receive(:find_by)
        .with(config_type: ::Config::TYPES[:workload_management])
        .and_return(nil)
      # begin block returns `nil` when find_by is nil (nil && …), not `false`
      expect(instance.send(:workload_config_enabled?)).to be_falsey
    end

    it 'is false when get_wlm is false and config hash has enabled: false' do
      allow(account).to receive(:get_wlm_config).and_return({ enabled: false })
      wlm_config_record = Struct.new(:config).new({ enabled: false })
      allow(account).to receive(:configs).and_return(configs)
      allow(configs).to receive(:find_by)
        .with(config_type: ::Config::TYPES[:workload_management])
        .and_return(wlm_config_record)
      expect(instance.send(:workload_config_enabled?)).to be false
    end

    it 'is false when serialized config is nil (try(:config) is nil)' do
      allow(account).to receive(:get_wlm_config).and_return({ enabled: false })
      wlm_config_record = Struct.new(:config).new(nil)
      allow(account).to receive(:configs).and_return(configs)
      allow(configs).to receive(:find_by)
        .with(config_type: ::Config::TYPES[:workload_management])
        .and_return(wlm_config_record)
      expect(instance.send(:workload_config_enabled?)).to be_falsey
    end

    it 'memoizes the true result from get_wlm_config' do
      call_count = 0
      allow(account).to receive(:get_wlm_config) do
        call_count += 1
        { enabled: true }
      end
      expect(instance.send(:workload_config_enabled?)).to be true
      expect(instance.send(:workload_config_enabled?)).to be true
      expect(call_count).to eq(1)
    end
  end

  describe '#validate_name' do
    let(:k) { includer_klass.call }
    let(:instance) { k.new }
    let(:sibling) { Struct.new(:name, :form_id, :workspace_id).new('f', 9, 1) }
    let(:parent) { double('Parent', flat_fields: [sibling]) }
    let(:empty_parent) { double('Parent', flat_fields: []) }

    it 'adds a name error when the composite key already exists on the form' do
      instance._parent_form = parent
      instance.name = 'f'
      instance.form_id = 9
      instance.workspace_id = 1
      instance.send(:validate_name)
      expect(instance.errors[:name]).to include('Field with the given name already exists')
    end

    it 'does not add an error when the key is not used by an existing field' do
      instance._parent_form = parent
      instance.name = 'other'
      instance.form_id = 9
      instance.workspace_id = 1
      instance.send(:validate_name)
      expect(instance.errors[:name]).to be_empty
    end

    it 'does not add an error when flat_fields is empty' do
      instance._parent_form = empty_parent
      instance.name = 'solo'
      instance.form_id = 1
      instance.workspace_id = 1
      instance.send(:validate_name)
      expect(instance.errors[:name]).to be_empty
    end
  end

  describe '#validate_planning_field' do
    let(:k) { includer_klass.call }
    let(:instance) { k.new }
    let(:wlm_key) { 'ticket_fields.workload_field_sync_error' }
    let(:i18n_msg) { 'workload field sync' }

    before { allow(I18n).to receive(:t).with(wlm_key).and_return(i18n_msg) }

    it 'returns without error when workload is on and field is visible' do
      allow(instance).to receive(:workload_config_enabled?).and_return(true)
      allow(instance).to receive(:visible).and_return(true)
      instance.send(:validate_planning_field)
      expect(instance.errors[:base]).to be_empty
    end

    it 'returns without error when workload is off and field is not visible' do
      allow(instance).to receive(:workload_config_enabled?).and_return(false)
      allow(instance).to receive(:visible).and_return(false)
      instance.send(:validate_planning_field)
      expect(instance.errors[:base]).to be_empty
    end

    it 'adds a base error when workload is on and the field is not visible' do
      allow(instance).to receive(:workload_config_enabled?).and_return(true)
      allow(instance).to receive(:visible).and_return(false)
      instance.send(:validate_planning_field)
      expect(instance.errors[:base]).to include(i18n_msg)
    end

    it 'adds a base error when workload is on and visible is not strictly true' do
      allow(instance).to receive(:workload_config_enabled?).and_return(true)
      allow(instance).to receive(:visible).and_return(nil)
      instance.send(:validate_planning_field)
      expect(instance.errors[:base]).to include(i18n_msg)
    end

    it 'adds a base error when workload is off and the field is still visible' do
      allow(instance).to receive(:workload_config_enabled?).and_return(false)
      allow(instance).to receive(:visible).and_return(true)
      instance.send(:validate_planning_field)
      expect(instance.errors[:base]).to include(i18n_msg)
    end
  end

  describe '#new_field?' do
    let(:k) { includer_klass.call }
    let(:instance) { k.new }
    let(:parent) { double('Parent', create_field?: true) }

    it 'is true when id is blank' do
      instance.id = nil
      expect(instance.send(:new_field?)).to be true
    end

    it 'is true when id is present and parent create_field? is true' do
      instance.id = 1
      instance._parent_form = parent
      allow(parent).to receive(:create_field?).with({ id: 1 }).and_return(true)
      expect(instance.send(:new_field?)).to be true
    end

    it 'is false when id is present and parent create_field? is false' do
      instance.id = 1
      instance._parent_form = parent
      allow(parent).to receive(:create_field?).with({ id: 1 }).and_return(false)
      expect(instance.send(:new_field?)).to be false
    end
  end

  describe '#sanitize_attributes' do
    it 'iterates each attribute, sanitizing values via safe_send' do
      k = includer_klass.call
      host = Class.new(k) do
        define_method(:attributes_to_sanitize) { %i[title] }
        attr_accessor :title
      end
      o = host.new
      o.title = "  <b>hi</b>  \n"
      allow(RailsFullSanitizer).to receive(:sanitize)
        .with("  <b>hi</b>  \n")
        .and_return("<b>hi</b>")

      o.send(:sanitize_attributes)
      expect(RailsFullSanitizer).to have_received(:sanitize).with("  <b>hi</b>  \n")
      expect(o.title).to eq('<b>hi</b>')
    end

    it 'does not call RailsFullSanitizer when the default attributes_to_sanitize is empty' do
      k = includer_klass.call
      o = k.new
      allow(RailsFullSanitizer).to receive(:sanitize)
      o.send(:sanitize_attributes)
      expect(RailsFullSanitizer).not_to have_received(:sanitize)
    end
  end
end
