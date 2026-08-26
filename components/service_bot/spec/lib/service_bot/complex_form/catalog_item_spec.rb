# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::ComplexForm::CatalogItem do
  include Catalog::ItemHelper
  include BusinessRuleHelper

  before { @agent.make_current }
  before_all do
    @agent.make_current
    @category = create_service_category
    @item = create_service_item(@category.id)
    @item.fields = [get_field({type: :nested_field})]
    @item.save!
  end

  describe '#complex?' do
    context 'when service item field is not complex' do
      it 'return false' do
        expect(ServiceBot::ComplexForm::CatalogItem.new(channel: :slack, item: @item).complex?).to be_falsey
      end
    end

    context 'when service item field limit is not exceeded' do
      it 'returns false' do
        expect(ServiceBot::ComplexForm::CatalogItem.new(channel: :slack, item: @item).send(:fields_limit_exceeded?)).to eq(false)
        expect(ServiceBot::ComplexForm::CatalogItem.new(channel: :slack, item: @item).complex?).to be_falsey
      end
    end

    context 'when complex fields are not present and multiturn' do
      it 'returns false for slack multiturn' do
        item = create_service_item(@category.id)
        item.fields = [get_field({type: :nested_field}), get_field({type: :custom_dropdown})]
        expect(ServiceBot::ComplexForm::CatalogItem.new(channel: :multiturn, item: item, channel_type: 'SLACK').send(:complex_fields_present?)).to eq(false)
        expect(ServiceBot::ComplexForm::CatalogItem.new(channel: :multiturn, item: item, channel_type: 'SLACK').complex?).to be_falsey
      end

      it 'returns false for msteams multiturn' do
        item = create_service_item(@category.id)
        item.fields = [get_field({type: :nested_field}), get_field({type: :custom_dropdown})]
        expect(ServiceBot::ComplexForm::CatalogItem.new(channel: :multiturn, item: item, channel_type: 'MS_TEAMS').send(:complex_fields_present?)).to eq(false)
        expect(ServiceBot::ComplexForm::CatalogItem.new(channel: :multiturn, item: item, channel_type: 'MS_TEAMS').complex?).to be_falsey
      end
    end

    context 'when complex fields are not present' do
      it 'returns false' do
        expect(ServiceBot::ComplexForm::CatalogItem.new(channel: :slack, item: @item).send(:complex_fields_present?)).to eq(false)
        expect(ServiceBot::ComplexForm::CatalogItem.new(channel: :slack, item: @item).complex?).to be_falsey
      end
    end

    context 'when complex fields are present' do
      it 'returns true' do
        expect(ServiceBot::ComplexForm::CatalogItem.new(channel: :msteams, item: @item).send(:complex_fields_present?)).to eq(true)
        expect(ServiceBot::ComplexForm::CatalogItem.new(channel: :msteams, item: @item).complex?).to be_truthy
      end
    end

    context 'when field has validation_enabled' do
      it 'returns true when field has validation_constraint and feature is enabled' do
        allow(Account.current).to receive(:service_catalog_custom_validation?).and_return(true)
        field = get_field({ type: :custom_text, label: 'Validated Field' })
        field[:field_options] ||= {}
        field[:field_options]['validation_constraint'] = '^[0-9]+$'
        item = create_service_item(@category.id)
        item.fields = [field]
        item.save!
        catalog_item = ServiceBot::ComplexForm::CatalogItem.new(channel: :slack, item: item)
        expect(catalog_item.send(:complex_fields_present?)).to eq(true)
        expect(catalog_item.complex?).to be_truthy
      end

      it 'returns false when feature is disabled even with validation_constraint' do
        allow(Account.current).to receive(:service_catalog_custom_validation?).and_return(false)
        field = get_field({ type: :custom_text, label: 'Validated Field' })
        field[:field_options] ||= {}
        field[:field_options]['validation_constraint'] = '^[0-9]+$'
        item = create_service_item(@category.id)
        item.fields = [field]
        item.save!
        catalog_item = ServiceBot::ComplexForm::CatalogItem.new(channel: :slack, item: item)
        expect(catalog_item.send(:complex_fields_present?)).to eq(false)
        expect(catalog_item.complex?).to be_falsey
      end

      it 'returns false when field has no validation_constraint' do
        allow(Account.current).to receive(:service_catalog_custom_validation?).and_return(true)
        item = create_service_item(@category.id)
        item.fields = [get_field({ type: :custom_text, label: 'Plain Field' })]
        item.save!
        catalog_item = ServiceBot::ComplexForm::CatalogItem.new(channel: :slack, item: item)
        expect(catalog_item.send(:complex_fields_present?)).to eq(false)
        expect(catalog_item.complex?).to be_falsey
      end
    end

    context 'when multiturn channel with mandatory_fields_only' do
      it 'returns true when mandatory field has validation_enabled' do
        allow(Account.current).to receive(:service_catalog_custom_validation?).and_return(true)
        field = get_field({ type: :custom_text, label: 'Validated Field', required: true })
        field[:field_options] ||= {}
        field[:field_options]['validation_constraint'] = '^[0-9]+$'
        item = create_service_item(@category.id)
        item.fields = [field]
        item.save!
        catalog_item = ServiceBot::ComplexForm::CatalogItem.new(channel: :multiturn, item: item, channel_type: 'SLACK')
        expect(catalog_item.send(:complex_fields_present?)).to eq(true)
        expect(catalog_item.complex?).to be_truthy
      end

      it 'returns false when non-mandatory field has validation_enabled (field not in item_fields)' do
        allow(Account.current).to receive(:service_catalog_custom_validation?).and_return(true)
        field = get_field({ type: :custom_text, label: 'Validated Field', required: false })
        field[:field_options] ||= {}
        field[:field_options]['validation_constraint'] = '^[0-9]+$'
        item = create_service_item(@category.id)
        item.fields = [field]
        item.save!
        catalog_item = ServiceBot::ComplexForm::CatalogItem.new(channel: :multiturn, item: item, channel_type: 'SLACK')
        expect(catalog_item.send(:item_fields)).to be_empty
        expect(catalog_item.send(:complex_fields_present?)).to eq(false)
        expect(catalog_item.complex?).to be_falsey
      end
    end
  end

  describe '#item_fields' do
    let!(:service_category) { create_service_category }
    let!(:non_mandatory_fields_item) { create_service_item_with_custom_fields(service_category.id, required: false, label_value: [:number, :decimal, :checkbox]) }

    context 'when channel with mandatory_fields_only false' do
      it 'returns servicebot fields' do
        expect(ServiceBot::ComplexForm::CatalogItem.new(channel: :slack, item: non_mandatory_fields_item).send(:item_fields)).to eq(non_mandatory_fields_item.servicebot_fields)
      end
    end

    context 'when channel with mandatory_fields_only true' do
      it 'returns item mandatory fields for slack multiturn' do
        expect(ServiceBot::ComplexForm::CatalogItem.new(channel: :multiturn, item: non_mandatory_fields_item, channel_type: 'SLACK').send(:item_fields)).to be_empty
      end

      it 'returns item mandatory fields for msteams multiturn' do
        expect(ServiceBot::ComplexForm::CatalogItem.new(channel: :multiturn, item: non_mandatory_fields_item, channel_type: 'MS_TEAMS').send(:item_fields)).to be_empty
      end
    end
  end

  describe '#slack_esm_workspace_enabled and esm_enhancements_enabled?' do
    context 'when complex fields are not present' do
      it 'returns false' do
        expect(ServiceBot::ComplexForm::CatalogItem.new(channel: :slack, item: @item).send(:complex_fields_present?)).to eq(false)
        expect(ServiceBot::ComplexForm::CatalogItem.new(channel: :slack, item: @item).complex?).to be_falsey
      end
    end

    context 'when section is present in form' do
      it 'returns false for complex_fields_present check' do
        @item.fields = [get_field({type: :section_dynamic_field})]
        expect(ServiceBot::ComplexForm::CatalogItem.new(channel: :slack, item: @item ).send(:complex_fields_present?)).to eq(false)
      end
    end

    context 'when section field is present in MSteams' do
      it 'returns true for complex_fields_present check' do
        @item.fields = [get_field({type: :section_dynamic_field})]
        expect(ServiceBot::ComplexForm::CatalogItem.new(channel: :msteams, item: @item ).send(:complex_fields_present?)).to eq(true)
      end
    end

    context 'when service item field limit is not exceeded' do
      it 'returns false' do
        item = create_service_item(@category.id)
        item.fields = [get_field({type: :nested_field}), get_field({type: :custom_dropdown}), get_field({type: :section_dynamic_field})]
        expect(ServiceBot::ComplexForm::CatalogItem.new(channel: :slack, item: item).send(:check_form_complexity?)).to eq(false)
        expect(ServiceBot::ComplexForm::CatalogItem.new(channel: :slack, item: item).complex?).to be_falsey
      end
    end

    context 'when multi_select_dropdown is present in form' do
      it 'returns false for complex_fields_present check' do
        @item.fields = [get_field({type: :custom_multi_select_dropdown})]
        expect(ServiceBot::ComplexForm::CatalogItem.new(channel: :slack, item: @item ).send(:complex_fields_present?)).to eq(false)
      end
    end

    context 'when service item field limit is exceeded and slack_esm_workspace_enabled' do
      it 'returns true' do
        @item.fields = [get_field({type: :nested_field}), get_field({type: :custom_dropdown}), get_field({type: :section_dynamic_field}), get_field({type: :section_dynamic_field}), get_field({type: :section_dynamic_field}), get_field({type: :section_dynamic_field}), get_field({type: :section_dynamic_field})]
        expect(ServiceBot::ComplexForm::CatalogItem.new(channel: :slack, item: @item).send(:check_form_complexity?)).to eq(true)
      end
    end
  end

  describe '#app_name' do
    let!(:service_category) { create_service_category }
    let!(:item) { create_service_item(service_category.id) }

    context 'when channel is msteams' do
      it 'always returns :msteams regardless of channel_type' do
        catalog_item = ServiceBot::ComplexForm::CatalogItem.new(channel: :msteams, item: item, channel_type: 'SLACK')
        expect(catalog_item.send(:app_name)).to eq(:msteams)
      end

      it 'returns :msteams even with nil channel_type' do
        catalog_item = ServiceBot::ComplexForm::CatalogItem.new(channel: :msteams, item: item, channel_type: nil)
        expect(catalog_item.send(:app_name)).to eq(:msteams)
      end

      it 'returns :msteams even with unknown channel_type' do
        catalog_item = ServiceBot::ComplexForm::CatalogItem.new(channel: :msteams, item: item, channel_type: 'UNKNOWN')
        expect(catalog_item.send(:app_name)).to eq(:msteams)
      end
    end
  end

  describe '#business_rules_supported?' do
    let!(:service_category) { create_service_category }
    let!(:item) { create_service_item(service_category.id) }

    context 'when channel_type is support_portal' do
      it 'returns true when item has business rules' do
        create_business_rule(module_type: BusinessRules::Constants::MODULE_TYPE[:service_request], state: BusinessRules::Constants::STATE[:active], item_id: item.id)
        catalog_item = ServiceBot::ComplexForm::CatalogItem.new(channel: :slack, item: item, channel_type: 'support_portal')
        expect(catalog_item.send(:business_rules_supported?)).to be_truthy
      end

      it 'returns false when item has no business rules' do
        catalog_item = ServiceBot::ComplexForm::CatalogItem.new(channel: :slack, item: item, channel_type: 'support_portal')
        expect(catalog_item.send(:business_rules_supported?)).to be_falsey
      end
    end

    context 'when channel_type is not support_portal' do
      let(:virtual_agent_app) { double('VirtualAgent::App', mandate_business_rules?: true) }
      let(:non_mandate_virtual_agent_app) { double('VirtualAgent::App', mandate_business_rules?: false) }

      it 'returns true when virtual agent mandates business rules and item has business rules' do
        allow(VirtualAgent::App).to receive(:new).and_return(virtual_agent_app)
        create_business_rule(module_type: BusinessRules::Constants::MODULE_TYPE[:service_request], state: BusinessRules::Constants::STATE[:active], item_id: item.id)
        catalog_item = ServiceBot::ComplexForm::CatalogItem.new(channel: :slack, item: item, channel_type: 'SLACK')
        expect(catalog_item.send(:business_rules_supported?)).to be_truthy
      end

      it 'returns false when virtual agent does not mandate business rules' do
        allow(VirtualAgent::App).to receive(:new).and_return(non_mandate_virtual_agent_app)
        create_business_rule(module_type: BusinessRules::Constants::MODULE_TYPE[:service_request], state: BusinessRules::Constants::STATE[:active], item_id: item.id)
        catalog_item = ServiceBot::ComplexForm::CatalogItem.new(channel: :slack, item: item, channel_type: 'SLACK')
        expect(catalog_item.send(:business_rules_supported?)).to be_falsey
      end

      context 'when channel is multiturn' do
        context 'with MS_TEAMS channel_type' do
          it 'returns true when item has business rules' do
            allow(VirtualAgent::App).to receive(:new).and_return(virtual_agent_app)
            create_business_rule(module_type: BusinessRules::Constants::MODULE_TYPE[:service_request], state: BusinessRules::Constants::STATE[:active], item_id: item.id)
            expect(ServiceBot::ComplexForm::CatalogItem.new(channel: :multiturn, item: item, channel_type: 'MS_TEAMS').send(:business_rules_supported?)).to be_truthy
          end

          it 'returns false when item has no business rules' do
            allow(VirtualAgent::App).to receive(:new).and_return(virtual_agent_app)
            expect(ServiceBot::ComplexForm::CatalogItem.new(channel: :multiturn, item: item, channel_type: 'MS_TEAMS').send(:business_rules_supported?)).to be_falsey
          end
        end

        context 'with SLACK channel_type' do
          it 'returns true when item has business rules' do
            allow(VirtualAgent::App).to receive(:new).and_return(virtual_agent_app)
            create_business_rule(module_type: BusinessRules::Constants::MODULE_TYPE[:service_request], state: BusinessRules::Constants::STATE[:active], item_id: item.id)
            expect(ServiceBot::ComplexForm::CatalogItem.new(channel: :multiturn, item: item, channel_type: 'SLACK').send(:business_rules_supported?)).to be_truthy
          end

          it 'returns false when item has no business rules' do
            allow(VirtualAgent::App).to receive(:new).and_return(virtual_agent_app)
            expect(ServiceBot::ComplexForm::CatalogItem.new(channel: :multiturn, item: item, channel_type: 'SLACK').send(:business_rules_supported?)).to be_falsey
          end
        end

        it 'uses correct supported fields configuration' do
          supported_fields = ServiceBot::ComplexForm::CatalogItem::CHANNEL_COMPLEX_FORM[:multiturn][:supported_fields].call
          expect(supported_fields).to eq(%w(text paragraph checkbox number decimal date url dropdown))
        end

        it 'uses correct section field supported configuration' do
          section_field_supported = ServiceBot::ComplexForm::CatalogItem::CHANNEL_COMPLEX_FORM[:multiturn][:section_field_supported]

          # Test with a field that has sections
          field_with_section = double('field', has_section?: true)
          expect(section_field_supported.call(field_with_section)).to be_falsey

          # Test with a field that doesn't have sections
          field_without_section = double('field', has_section?: false)
          expect(section_field_supported.call(field_without_section)).to be_truthy
        end

        it 'resolves app name correctly for MS_TEAMS' do
          catalog_item = ServiceBot::ComplexForm::CatalogItem.new(channel: :multiturn, item: item, channel_type: 'MS_TEAMS')
          expect(catalog_item.send(:app_name)).to eq(:msteams)
        end

        it 'resolves app name correctly for SLACK' do
          catalog_item = ServiceBot::ComplexForm::CatalogItem.new(channel: :multiturn, item: item, channel_type: 'SLACK')
          expect(catalog_item.send(:app_name)).to eq(:service_bot_slack)
        end

        it 'resolves app name correctly for unknown channel type' do
          catalog_item = ServiceBot::ComplexForm::CatalogItem.new(channel: :multiturn, item: item, channel_type: 'UNKNOWN')
          expect(catalog_item.send(:app_name)).to eq(:service_bot_slack)
        end

        it 'resolves app name correctly for SUPPORT_PORTAL channel type' do
          catalog_item = ServiceBot::ComplexForm::CatalogItem.new(channel: :multiturn, item: item, channel_type: 'SUPPORT_PORTAL')
          expect(catalog_item.send(:app_name)).to eq(:support_portal)
        end

        it 'resolves app name correctly for nil channel type' do
          catalog_item = ServiceBot::ComplexForm::CatalogItem.new(channel: :multiturn, item: item, channel_type: nil)
          expect(catalog_item.send(:app_name)).to eq(:service_bot_slack)
        end
      end
    end
  end

  context 'gchat channel configuration' do
    it 'defines the gchat entry in CHANNEL_COMPLEX_FORM' do
      gchat_config = ServiceBot::ComplexForm::CatalogItem::CHANNEL_COMPLEX_FORM[:gchat]
      expect(gchat_config).not_to be_nil
    end

    it 'returns :gchat as app_name for gchat channel' do
      catalog_item = ServiceBot::ComplexForm::CatalogItem.new(channel: :gchat, item: @item, channel_type: 'GCHAT')
      expect(catalog_item.send(:app_name)).to eq(:gchat)
    end

    it 'uses correct supported_fields for gchat' do
      supported = ServiceBot::ComplexForm::CatalogItem::CHANNEL_COMPLEX_FORM[:gchat][:supported_fields].call
      expect(supported).to include('text', 'paragraph', 'checkbox', 'number', 'decimal', 'date', 'url', 'dropdown')
    end

    it 'section_field_supported always returns true for gchat' do
      section_supported = ServiceBot::ComplexForm::CatalogItem::CHANNEL_COMPLEX_FORM[:gchat][:section_field_supported]
      any_field = double('field', has_section?: true)
      expect(section_supported.call(any_field)).to be true
    end

    context 'when complex fields are not present' do
      it 'returns false for gchat channel' do
        item = create_service_item(@category.id)
        item.fields = [get_field({ type: :custom_text })]
        expect(ServiceBot::ComplexForm::CatalogItem.new(channel: :gchat, item: item).complex?).to be_falsey
      end
    end
  end
end
