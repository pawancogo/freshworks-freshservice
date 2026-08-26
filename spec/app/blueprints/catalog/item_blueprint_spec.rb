# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Catalog::ItemBlueprint, type: :blueprint do
  include Catalog::ItemHelper
  let(:item) { Catalog::Item.new }
  before(:each) do
    allow(item).to receive(:multiturn_supported?).and_return(true)
    allow(item).to receive(:mandatory_fields).and_return([])
    allow(item).to receive(:catalog_item_url).and_return([])
  end
  describe '#render_as_hash' do
    context 'multiturn'  do
      it 'should receive workspace_id' do
        params = { realm_workspace_id: '12ADHER'}
        expect(item).to receive(:multiturn_supported?).with(workspace_id: '12ADHER', channel_type: nil).and_return(true)
        Catalog::ItemBlueprint.render_as_hash([item], view: :multiturn, root: :service_item, params: params)
      end
      it 'returns multiturn_supported true' do
        params = { realm_workspace_id: '12ADHER'}
        expect(item).to receive(:multiturn_supported?).with(workspace_id: '12ADHER', channel_type: nil).and_return(true)
        response = Catalog::ItemBlueprint.render_as_hash([item], view: :multiturn, root: :service_item, params: params)
        expect(response[:service_item].first[:multiturn_supported]).to eq(true)
      end
    end
    context 'freddy_acl' do
      it 'should receive workspace_id' do
        params = { realm_workspace_id: '12ADHER'}
        expect(item).to receive(:multiturn_supported?).with(workspace_id: '12ADHER', channel_type: nil).and_return(true)
        allow(item).to receive(:mandatory_fields).and_return([])
        response = Catalog::ItemBlueprint.render_as_hash([item], view: :freddy_acl, root: :service_item, params: params)
        expect(response[:service_item].first[:multiturn_supported]).to eq(true)
      end
    end

    context 'private_channel view with dependent fields' do
      let(:catalog_item) { Catalog::Item.new(id: 1, name: 'Test Item') }
      let(:dependent_field) do
        double('DependentField',
          id: 'field-123',
          field_type: 'nested_field',
          label: 'Country',
          dependent?: true,
          nested_field?: false
        )
      end

      before do
        allow(catalog_item).to receive(:multiturn_supported?).and_return(false)
        allow(catalog_item).to receive(:mandatory_fields).and_return([])
        allow(catalog_item).to receive(:catalog_item_url).and_return([])
        allow(catalog_item).to receive(:visible_fields).and_return([dependent_field])
      end

      it 'passes include_nested_choice_objs: true to custom_field_as_json_v2' do
        allow(Account.current).to receive(:esm_service_items_prefill?).and_return(true)

        expect(catalog_item).to receive(:custom_field_as_json_v2).with(
          hash_including(include_nested_choice_objs: true)
        ).and_return([])

        Catalog::ItemBlueprint.render_as_hash(catalog_item, view: :private_channel)
      end

      it 'returns enriched nested field structure when feature flag is enabled' do
        allow(Account.current).to receive(:esm_service_items_prefill?).and_return(true)

        # Mock the enriched response with choices and fields
        enriched_fields = [
          {
            id: 'field-123',
            label: 'Country',
            type: 501,
            choices: [
              { id: 'choice-1', value: 'India', dependent_ids: { choice: [] } }
            ],
            fields: [
              { id: 'nested-1', label: 'State', type: 501 }
            ]
          }
        ]

        allow(catalog_item).to receive(:custom_field_as_json_v2).and_return(enriched_fields)

        result = Catalog::ItemBlueprint.render_as_hash(catalog_item, view: :private_channel)

        expect(result[:custom_fields]).to eq(enriched_fields)
        expect(result[:custom_fields].first).to have_key(:choices)
        expect(result[:custom_fields].first).to have_key(:fields)
        expect(result[:custom_fields].first).to have_key(:type)
      end
    end

    context 'channel_api_v2 view with custom_fields includes parameter' do
      let(:catalog_item) { Catalog::Item.new(id: 1, name: 'Test Item') }

      before do
        allow(catalog_item).to receive(:multiturn_supported?).and_return(false)
        allow(catalog_item).to receive(:mandatory_fields).and_return([])
        allow(catalog_item).to receive(:catalog_item_url).and_return([])
      end

      it 'passes includes array to custom_field_as_json_v2' do
        allow(catalog_item).to receive(:visible_fields).and_return([])

        expect(catalog_item).to receive(:custom_field_as_json_v2).with(
          hash_including(includes: ['custom_fields'])
        ).and_return([])

        Catalog::ItemBlueprint.render_as_hash(
          catalog_item,
          view: :channel_api_v2,
          includes: ['custom_fields']
        )
      end

      it 'includes type field for fields when includes contains custom_fields' do
        field_with_type = {
          id: 'field-1',
          label: 'Text Field',
          type: 1001, # Numeric type ID
          field_type: 'custom_text'
        }

        allow(catalog_item).to receive(:visible_fields).and_return([])
        allow(catalog_item).to receive(:custom_field_as_json_v2).and_return([field_with_type])

        result = Catalog::ItemBlueprint.render_as_hash(
          catalog_item,
          view: :channel_api_v2,
          includes: ['custom_fields']
        )

        expect(result[:custom_fields].first).to have_key(:type)
        expect(result[:custom_fields].first[:type]).to be_a(Integer)
      end

      it 'does not render custom_fields when includes does not contain custom_fields' do
        allow(catalog_item).to receive(:visible_fields).and_return([])

        result = Catalog::ItemBlueprint.render_as_hash(
          catalog_item,
          view: :channel_api_v2,
          includes: []
        )

        expect(result).not_to have_key(:custom_fields)
      end

      it 'evaluates the conditional check for custom_fields presence (covers line 117) - with custom_fields in includes' do
        allow(catalog_item).to receive(:visible_fields).and_return([])
        allow(catalog_item).to receive(:custom_field_as_json_v2).and_return([{ id: '1', label: 'Field' }])

        # Test with includes containing custom_fields - the lambda should evaluate to true
        # This covers the TRUE branch of the conditional on line 117
        result_with_includes = Catalog::ItemBlueprint.render_as_hash(
          catalog_item,
          view: :channel_api_v2,
          includes: ['custom_fields']
        )
        expect(result_with_includes).to have_key(:custom_fields)
        expect(catalog_item).to have_received(:custom_field_as_json_v2).with(
          hash_including(requester: false, includes: ['custom_fields'])
        )
      end

      it 'evaluates the conditional check for custom_fields presence (covers line 117) - without custom_fields in includes' do
        allow(catalog_item).to receive(:visible_fields).and_return([])
        allow(catalog_item).to receive(:custom_field_as_json_v2).and_return([])

        # Test with includes NOT containing custom_fields - the lambda should evaluate to false
        # This covers the FALSE branch when includes is present but doesn't contain 'custom_fields'
        result_without_custom_fields = Catalog::ItemBlueprint.render_as_hash(
          catalog_item,
          view: :channel_api_v2,
          includes: ['other_field']
        )
        expect(result_without_custom_fields).not_to have_key(:custom_fields)
        expect(catalog_item).not_to have_received(:custom_field_as_json_v2)
      end

      it 'evaluates the conditional check for custom_fields presence (covers line 117) - with nil includes' do
        allow(catalog_item).to receive(:visible_fields).and_return([])
        allow(catalog_item).to receive(:custom_field_as_json_v2).and_return([])

        # Test with nil includes - the safe navigation operator should return nil, lambda returns false
        # This covers the &. operator on line 117
        result_with_nil_includes = Catalog::ItemBlueprint.render_as_hash(
          catalog_item,
          view: :channel_api_v2,
          includes: nil
        )
        expect(result_with_nil_includes).not_to have_key(:custom_fields)
        expect(catalog_item).not_to have_received(:custom_field_as_json_v2)
      end

      it 'evaluates the conditional check for custom_fields presence (covers line 117) - without includes option' do
        allow(catalog_item).to receive(:visible_fields).and_return([])
        allow(catalog_item).to receive(:custom_field_as_json_v2).and_return([])

        # Test without includes option at all - options[:includes] will be nil
        # This covers the case where options hash doesn't have :includes key
        result_no_includes = Catalog::ItemBlueprint.render_as_hash(
          catalog_item,
          view: :channel_api_v2
        )
        expect(result_no_includes).not_to have_key(:custom_fields)
        expect(catalog_item).not_to have_received(:custom_field_as_json_v2)
      end

      it 'evaluates the conditional check for custom_fields presence (covers line 117) - with empty includes array' do
        allow(catalog_item).to receive(:visible_fields).and_return([])
        allow(catalog_item).to receive(:custom_field_as_json_v2).and_return([])

        # Test with empty includes array - should evaluate to false
        result_empty_includes = Catalog::ItemBlueprint.render_as_hash(
          catalog_item,
          view: :channel_api_v2,
          includes: []
        )
        expect(result_empty_includes).not_to have_key(:custom_fields)
        expect(catalog_item).not_to have_received(:custom_field_as_json_v2)
      end

      it 'executes the custom_fields block when condition is true' do
        allow(catalog_item).to receive(:visible_fields).and_return([])

        # This ensures the block (line 118) is executed after the condition (line 117) passes
        expect(catalog_item).to receive(:custom_field_as_json_v2).with(
          hash_including(requester: false, includes: ['custom_fields'])
        ).and_return([])

        Catalog::ItemBlueprint.render_as_hash(
          catalog_item,
          view: :channel_api_v2,
          includes: ['custom_fields']
        )
      end
    end

    # ── Line coverage: :config_dependencies view, `dependencies` field block (line 348) ──
    context ':config_dependencies view — dependencies field block' do
      it 'delegates to Catalog::ItemTransformer#apply_config_dependency_transforms! and returns accumulated dependency rows' do
        catalog_item = Catalog::Item.new(id: 1, name: 'Test Item')
        transformer = instance_double(Catalog::ItemTransformer)
        dep_rows = [{ api_name: 'tpl_a', module_type: 'ChecklistTemplateConfiguration' }]
        allow(Catalog::ItemTransformer).to receive(:new).and_return(transformer)
        expect(transformer).to receive(:apply_config_dependency_transforms!).with(catalog_item)
        allow(transformer).to receive(:dependency_hash).and_return({ dependencies: dep_rows })

        block = Catalog::ItemBlueprint.instance_variable_get(:@view_collection).views[:config_dependencies].fields[:dependencies].instance_variable_get(:@options)[:block]
        result = block.call(catalog_item, {})
        expect(result).to eq(dep_rows)
      end

      it 'handles nil dependency_hash[:dependencies] by defaulting to empty array' do
        catalog_item = Catalog::Item.new(id: 2, name: 'Another Item')
        transformer = instance_double(Catalog::ItemTransformer)
        allow(Catalog::ItemTransformer).to receive(:new).and_return(transformer)
        allow(transformer).to receive(:apply_config_dependency_transforms!).with(catalog_item)
        # start with a bare hash so :dependencies defaults via ||=
        dep_hash = {}
        allow(transformer).to receive(:dependency_hash).and_return(dep_hash)

        block = Catalog::ItemBlueprint.instance_variable_get(:@view_collection).views[:config_dependencies].fields[:dependencies].instance_variable_get(:@options)[:block]
        result = block.call(catalog_item, {})
        expect(result).to eq([])
        expect(dep_hash[:dependencies]).to eq([])
      end
    end

    context 'gchat_suggested_items_view' do
      let(:gchat_catalog_item) do
        Catalog::Item.new(
          id: 42,
          name: 'GChat catalog item',
          display_id: 1001,
          short_description: 'Short description for GChat'
        ).tap do |i|
          allow(i).to receive(:multiturn_supported?).and_return(false)
          allow(i).to receive(:mandatory_fields).and_return([])
          allow(i).to receive(:currency_symbol).and_return('$')
          allow(i).to receive(:cost_for_portal).and_return('10.00')
          allow(i).to receive(:icon_url).with(expiry: 7.days.to_i).and_return('https://cdn.example.com/icon.png')
          allow(i).to receive(:catalog_item_url).and_return('https://example.com/support/catalog/items/42')
        end
      end

      it 'includes channel_view fields (channel_common + short_description + icon_url) and maps catalog_item_url to url' do
        result = Catalog::ItemBlueprint.render_as_hash(gchat_catalog_item, view: :gchat_suggested_items_view)

        expect(result[:name]).to eq('GChat catalog item')
        expect(result[:display_id]).to eq(1001)
        expect(result[:currency_symbol]).to eq('$')
        expect(result[:cost]).to eq('10.00')
        expect(result[:short_description]).to eq('Short description for GChat')
        expect(result[:icon_url]).to eq('https://cdn.example.com/icon.png')
        expect(result[:url]).to eq('https://example.com/support/catalog/items/42')
      end
    end

    context 'channel_common' do
      let(:catalog_item) do
        Catalog::Item.new(name: 'Common Item', display_id: 200).tap do |i|
          allow(i).to receive(:currency_symbol).and_return('€')
          allow(i).to receive(:cost_for_portal).and_return('25.50')
        end
      end

      it 'renders name, display_id, currency_symbol and cost_for_portal as cost' do
        result = described_class.render_as_hash(catalog_item, view: :channel_common)

        expect(result[:name]).to eq('Common Item')
        expect(result[:display_id]).to eq(200)
        expect(result[:currency_symbol]).to eq('€')
        expect(result[:cost]).to eq('25.50')
      end
    end

    context 'channel_view' do
      let(:catalog_item) do
        Catalog::Item.new(name: 'Channel Item', display_id: 300, short_description: 'A channel item').tap do |i|
          allow(i).to receive(:currency_symbol).and_return('$')
          allow(i).to receive(:cost_for_portal).and_return('5.00')
          allow(i).to receive(:icon_url).with(expiry: 7.days.to_i).and_return('https://cdn.example.com/channel_icon.png')
        end
      end

      it 'includes channel_common fields plus short_description and icon_url with 7-day expiry' do
        result = described_class.render_as_hash(catalog_item, view: :channel_view)

        expect(result[:name]).to eq('Channel Item')
        expect(result[:display_id]).to eq(300)
        expect(result[:short_description]).to eq('A channel item')
        expect(result[:icon_url]).to eq('https://cdn.example.com/channel_icon.png')
        expect(result[:cost]).to eq('5.00')
      end
    end

    context 'va_slack_suggested_items_view' do
      let(:catalog_item) do
        Catalog::Item.new(name: 'Slack Item', display_id: 400, short_description: 'Slack description').tap do |i|
          allow(i).to receive(:currency_symbol).and_return('$')
          allow(i).to receive(:cost_for_portal).and_return('15.00')
          allow(i).to receive(:icon_url).with(expiry: 7.days.to_i).and_return('https://cdn.example.com/slack_icon.png')
          allow(i).to receive(:catalog_item_url).and_return('https://example.com/support/catalog/items/400')
        end
      end

      it 'includes channel_view fields and maps catalog_item_url to url' do
        result = described_class.render_as_hash(catalog_item, view: :va_slack_suggested_items_view)

        expect(result[:name]).to eq('Slack Item')
        expect(result[:display_id]).to eq(400)
        expect(result[:short_description]).to eq('Slack description')
        expect(result[:icon_url]).to eq('https://cdn.example.com/slack_icon.png')
        expect(result[:url]).to eq('https://example.com/support/catalog/items/400')
      end
    end

    context 'channel_info' do
      let(:catalog_item) do
        Catalog::Item.new(name: 'Info Item', display_id: 500, short_description: 'Info desc').tap do |i|
          allow(i).to receive(:currency_symbol).and_return('$')
          allow(i).to receive(:cost_for_portal).and_return('8.00')
          allow(i).to receive(:icon_url).with(expiry: 7.days.to_i).and_return('https://cdn.example.com/info_icon.png')
          allow(i).to receive(:delivery_time_for_portal).and_return(48)
          allow(i).to receive(:va_complex_form?).and_return(true)
        end
      end

      it 'renders delivery_time when delivery_time_visibility is true' do
        allow(catalog_item).to receive(:delivery_time_visibility).and_return(true)

        result = described_class.render_as_hash(catalog_item, view: :channel_info)

        expect(result[:delivery_time]).to eq(48)
        expect(result[:open_in_portal]).to be true
        expect(result[:name]).to eq('Info Item')
      end

      it 'excludes delivery_time when delivery_time_visibility is false' do
        allow(catalog_item).to receive(:delivery_time_visibility).and_return(false)

        result = described_class.render_as_hash(catalog_item, view: :channel_info)

        expect(result).not_to have_key(:delivery_time)
      end

      it 'renders open_in_portal as false when form is not complex' do
        allow(catalog_item).to receive(:delivery_time_visibility).and_return(false)
        allow(catalog_item).to receive(:va_complex_form?).and_return(false)

        result = described_class.render_as_hash(catalog_item, view: :channel_info)

        expect(result[:open_in_portal]).to be false
      end
    end

    context 'channel_form' do
      let(:catalog_item) do
        Catalog::Item.new(name: 'Form Item', display_id: 600).tap do |i|
          allow(i).to receive(:currency_symbol).and_return('$')
          allow(i).to receive(:cost_for_portal).and_return('12.00')
          allow(i).to receive(:is_quantity_visible?).and_return(true)
        end
      end

      it 'renders quantity_visible and form_data' do
        form_data = { fields: [{ id: 1, label: 'Name' }] }
        params = { some_param: 'value' }
        errors = []
        form_handler = double('SrFormHandler', build: form_data)
        allow(ServiceBot::Services::SrFormHandler).to receive(:new).with(catalog_item, params, errors).and_return(form_handler)

        result = described_class.render_as_hash(catalog_item, view: :channel_form, params: params, errors: errors)

        expect(result[:quantity_visible]).to be true
        expect(result[:form_data]).to eq(form_data)
        expect(result[:name]).to eq('Form Item')
        expect(result[:cost]).to eq('12.00')
      end
    end

    context 'service_bot' do
      let(:catalog_item) do
        Catalog::Item.new(id: 10, name: 'Bot Item', display_id: 700, short_description: 'Bot short desc').tap do |i|
          allow(i).to receive(:icon_url).and_return('https://cdn.example.com/bot_icon.png')
          allow(i).to receive(:servicebot_fields).and_return([])
        end
      end

      context 'when user is a customer' do
        before do
          allow(User.current).to receive(:customer?).and_return(true)
        end

        it 'renders cost when cost is present and cost_visibility is true' do
          catalog_item.cost = 50.0
          catalog_item.cost_visibility = true
          catalog_item.delivery_time = 24
          catalog_item.delivery_time_visibility = true
          catalog_item.quantity_visibility = true

          result = described_class.render_as_hash(catalog_item, view: :service_bot)

          expect(result[:id]).to eq(700)
          expect(result[:name]).to eq('Bot Item')
          expect(result[:short_description]).to eq('Bot short desc')
          expect(result[:cost]).to eq(50.0)
          expect(result[:delivery_time]).to eq(24)
          expect(result[:quantity_visibility]).to be true
        end

        it 'excludes cost when cost_visibility is false' do
          catalog_item.cost = 50.0
          catalog_item.cost_visibility = false
          catalog_item.delivery_time = nil

          result = described_class.render_as_hash(catalog_item, view: :service_bot)

          expect(result).not_to have_key(:cost)
        end

        it 'excludes delivery_time when delivery_time_visibility is false' do
          catalog_item.cost = nil
          catalog_item.delivery_time = 24
          catalog_item.delivery_time_visibility = false

          result = described_class.render_as_hash(catalog_item, view: :service_bot)

          expect(result).not_to have_key(:delivery_time)
        end
      end

      context 'when user is an agent' do
        before do
          allow(User.current).to receive(:customer?).and_return(false)
        end

        it 'renders cost when cost is present regardless of cost_visibility' do
          catalog_item.cost = 50.0
          catalog_item.cost_visibility = false

          result = described_class.render_as_hash(catalog_item, view: :service_bot)

          expect(result[:cost]).to eq(50.0)
        end

        it 'renders delivery_time when present regardless of visibility' do
          catalog_item.delivery_time = 72
          catalog_item.delivery_time_visibility = false

          result = described_class.render_as_hash(catalog_item, view: :service_bot)

          expect(result[:delivery_time]).to eq(72)
        end

        it 'excludes cost when cost is nil' do
          catalog_item.cost = nil

          result = described_class.render_as_hash(catalog_item, view: :service_bot)

          expect(result).not_to have_key(:cost)
        end
      end

      it 'includes fields association when options[:fields] is truthy' do
        allow(User.current).to receive(:customer?).and_return(false)
        catalog_item.cost = nil
        catalog_item.delivery_time = nil

        result = described_class.render_as_hash(catalog_item, view: :service_bot, fields: true)

        expect(result).to have_key(:fields)
      end

      it 'excludes fields association when options[:fields] is falsey' do
        allow(User.current).to receive(:customer?).and_return(false)
        catalog_item.cost = nil
        catalog_item.delivery_time = nil

        result = described_class.render_as_hash(catalog_item, view: :service_bot, fields: false)

        expect(result).not_to have_key(:fields)
      end
    end

    context 'catalog_item_filter' do
      let(:catalog_item) do
        Catalog::Item.new(id: 11, name: 'Filter Item').tap do |i|
          allow(i).to receive(:translated_name).and_return('Translated Filter Item')
        end
      end

      it 'renders id and translated_name as name' do
        result = described_class.render_as_hash(catalog_item, view: :catalog_item_filter)

        expect(result[:id]).to eq(11)
        expect(result[:name]).to eq('Translated Filter Item')
      end
    end

    context 'search_autocomplete' do
      let(:catalog_item) do
        Catalog::Item.new(id: 12, name: 'Search Item').tap do |i|
          allow(i).to receive(:translated_name).and_return('Translated Search Item')
        end
      end

      it 'renders name as value when translate is false' do
        result = described_class.render_as_hash(catalog_item, view: :search_autocomplete, translate: false)

        expect(result[:id]).to eq(12)
        expect(result[:value]).to eq('Search Item')
      end

      it 'renders translated_name as value when translate is true' do
        result = described_class.render_as_hash(catalog_item, view: :search_autocomplete, translate: true)

        expect(result[:id]).to eq(12)
        expect(result[:value]).to eq('Translated Search Item')
      end
    end

    context 'minimal' do
      let(:catalog_item) { Catalog::Item.new(id: 13, display_id: 800, name: 'Minimal Item') }

      it 'renders only id, display_id and name' do
        result = described_class.render_as_hash(catalog_item, view: :minimal)

        expect(result[:id]).to eq(13)
        expect(result[:display_id]).to eq(800)
        expect(result[:name]).to eq('Minimal Item')
        expect(result.keys).to contain_exactly(:id, :display_id, :name)
      end
    end

    context 'basic_info' do
      let(:catalog_item) { Catalog::Item.new(id: 14, name: 'Basic Item') }

      it 'renders only id and name' do
        result = described_class.render_as_hash(catalog_item, view: :basic_info)

        expect(result[:id]).to eq(14)
        expect(result[:name]).to eq('Basic Item')
        expect(result.keys).to contain_exactly(:id, :name)
      end
    end

    context 'get_document_fulfillment_settings' do
      it 'returns settings hash when document_template is present' do
        template = double('DocumentTemplate',
                          restricted: true,
                          esign_template?: false,
                          resolved_esign_app_id: 'app_123')
        item = double('CatalogItem', document_template: template)

        result = described_class.get_document_fulfillment_settings(item)

        expect(result[:restricted_document]).to be true
        expect(result[:esign_document]).to be false
        expect(result[:resolved_esign_app_id]).to eq('app_123')
      end

      it 'returns nil when document_template is blank' do
        item = double('CatalogItem', document_template: nil)

        result = described_class.get_document_fulfillment_settings(item)

        expect(result).to be_nil
      end
    end
  end
end
