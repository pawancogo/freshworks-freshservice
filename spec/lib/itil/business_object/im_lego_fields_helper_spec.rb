# frozen_string_literal: true
# rubocop:disable all
require 'spec_helper'

describe Itil::BusinessObject::ImLegoFieldsHelper do
	include Ticket::TicketFieldsSpecHelper
	include Catalog::ItemHelper
	include TicketHelper
	include WorkspaceHelper
	include ContactFieldsHelper

	before_all do
    @account = Account.current
    create_base_workspaces
    Workspace.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).make_current
  end

	context 'test ImLegoFieldsHelper module entity methods' do
		it 'should transform and resolve workflow reader filters with ticket fields - custom dependent dropdown' do
      options = {}
      options[:field_choices] = [
          { 'label' => 'Australia', 'position' => '0', 'nested_options' => [
            { 'label' => 'New South Wales',
              'position' => '0',
              'nested_options' => [{ 'label' => 'Sydney', 'position' => '0' }] },
            { 'label' => 'Queensland',
              'position' => '0',
              'nested_options' => [{ 'label' => 'Brisbane', 'position' => '0' }] }
          ]}
      ]
			result = create_ticket_nested_field(options)
			lvl1_ticket_field = result[0]
			lvl2_ticket_field = lvl1_ticket_field.nested_fields.first
			lvl3_ticket_field = lvl1_ticket_field.nested_fields.last
			choice1 = lvl1_ticket_field.picklist_values.first
			choice2 = choice1.picklist_values.first
			choice3 = choice2.picklist_values.first

			filter = {
				'name' => lvl1_ticket_field.name,
				'operator' => 'is',
				'field_type' => 'nested_field',
				'value' => choice1.id,
				'rule_type' => 'nested_rule',
				'nested_rules' => [
					{
						'name' => lvl2_ticket_field.name,
						'value' => choice2.id,
						'column_name' => lvl2_ticket_field.name
					},
					{
						'name' => lvl3_ticket_field.name,
						'value' => choice3.id,
						'column_name' => lvl3_ticket_field.name
					}
				]
			}

			lego_field = LegoEntityFaker.lego_entity_field(:section, {
				'field_id' => lvl1_ticket_field.id,
				'source_id' => Itil::BusinessObject::BoConstants::DD_SOURCE_ID_BY_NAME[:ticket],
				'field_type' => Itil::BusinessObject::BoConstants::FIELD_OPTIONS_FIELD_TYPE[:dependent_dd]
			})

			filter = Itil::BusinessObject::ImLegoFieldsHelper.transform_cond_value(lego_field, filter)

			expect(filter.key?(:resolver_meta)).to be_truthy
			expect(filter.key?(:name_api_name)).to be_truthy
			expect(filter.key?(:name_module_type)).to be_truthy

			expect(filter.dig('value')).to eq(choice1.id)

			inst_config = InstanceManagement::Modules::TicketFieldConfiguration.new
			expect(inst_config).to(receive(:resolve))
			resolved_filter = Itil::BusinessObject::ImLegoFieldsHelper.resolve_filter_value(filter.stringify_keys, inst_config)

			expect(resolved_filter.dig(:value)).to eq(choice1.id)

			lvl1_ticket_field.destroy
		end

		it 'should transform and resolve workflow reader filters with catalog item fields - dependent dropdown' do
      allow(InstanceManagement::InstanceModulesConfiguration).to receive(:fetch_configuration).with(:instance_configurations, :CONFIGURATIONS).and_return(InstanceManagement::Constants.const_get(:CONFIGURATIONS))
			category = create_service_category
			catalog_item = create_service_item_with_all_custom_fields(category.id)

			lvl1_sr_field = catalog_item.fields.find { |field| field.field_type.eql?('nested_field') }
			lvl2_sr_field = lvl1_sr_field.nested_fields.first
			lvl3_sr_field = lvl1_sr_field.nested_fields.last

			choice1 = lvl1_sr_field.choices.first
			choice2 = lvl2_sr_field.choices.first
			choice3 = lvl3_sr_field.choices.first

			filter = {
				'name' => lvl1_sr_field.name,
				'operator' => 'is',
				'field_type' => 'nested_field',
				'value' => choice1.id,
				'rule_type' => 'nested_rule',
				'nested_rules' => [
					{
						'name' => lvl2_sr_field.name,
						'value' => choice2.id,
						'column_name' => lvl2_sr_field.name
					},
					{
						'name' => lvl3_sr_field.name,
						'value' => choice3.id,
						'column_name' => lvl3_sr_field.name
					}
				]
			}

			lego_field = LegoEntityFaker.lego_entity_field(:section, {
				'catalog_item_id' => catalog_item.id,
				'field_id' => lvl1_sr_field.id,
				'source_id' => Itil::BusinessObject::BoConstants::DD_SOURCE_ID_BY_NAME[:service_item],
				'field_type' => Itil::BusinessObject::BoConstants::FIELD_OPTIONS_FIELD_TYPE[:dependent_dd]
			})

			filter = Itil::BusinessObject::ImLegoFieldsHelper.transform_cond_value(lego_field, filter)

			expect(filter.key?(:resolver_meta)).to be_truthy
			expect(filter.dig('value')).to eq(choice1.api_name)

			resolved_filter = Itil::BusinessObject::ImLegoFieldsHelper.resolve_filter_value(filter.stringify_keys, InstanceManagement::Modules::TicketFieldConfiguration.new)
			# Please do not change the rspec fix the code leading to failure
			expect(resolved_filter.dig(:value)).to eq(choice1.id)

			category.destroy
		end

		it 'should transform and resolve workflow reader filters with ticket fields - custom dropdown' do
			dropdown_field = create_dropdown_field
			choice1 = dropdown_field.picklist_values.first

			filter = {
				'name' => dropdown_field.name,
				'operator' => 'is',
				'value' => choice1.id,
			}

			lego_field = LegoEntityFaker.lego_entity_field(:section, {
				'field_id' => dropdown_field.id,
				'source_id' => Itil::BusinessObject::BoConstants::DD_SOURCE_ID_BY_NAME[:ticket],
				'field_type' => Itil::BusinessObject::BoConstants::FIELD_OPTIONS_FIELD_TYPE[:drop_down]
			})

			filter = Itil::BusinessObject::ImLegoFieldsHelper.transform_cond_value(lego_field, filter)

			expect(filter.key?(:resolver_meta)).to be_truthy
			expect(filter.dig('value')).to eq(choice1.id)

			resolved_filter = Itil::BusinessObject::ImLegoFieldsHelper.resolve_filter_value(filter.stringify_keys, InstanceManagement::Modules::TicketFieldConfiguration.new)
			expect(resolved_filter.dig(:value)).to eq(choice1.id)
		end

		it 'should transform and resolve workflow reader filters with requester fields - custom dropdown' do
			cf_field_name = Faker::Lorem.characters(number: 10)
    	dropdown_field = create_contact_field(cf_params(type: "text", field_type: "custom_dropdown", label: cf_field_name, editable_in_signup: "true"))
    	['apple','samsung','lenovo'].each_with_index do |choice_value, index|
      	choice = dropdown_field.custom_field_choices.new(value: choice_value, position: index + 1)
      	choice.account_id = dropdown_field.account_id
      	choice.save
      end
    	choice1 = dropdown_field.custom_field_choices.first

			filter = {
				'name' => dropdown_field.name,
				'operator' => 'is',
				'value' => choice1.display_id.to_s,
			}

			lego_field = LegoEntityFaker.lego_entity_field(:section, {
				'field_id' => dropdown_field.id,
				'source_id' => Itil::BusinessObject::BoConstants::DD_SOURCE_ID_BY_NAME[:requester],
				'field_type' => Itil::BusinessObject::BoConstants::FIELD_OPTIONS_FIELD_TYPE[:drop_down]
			})

			filter_res = Itil::BusinessObject::ImLegoFieldsHelper.transform_cond_value(lego_field, filter)
			expect(filter_res.key?(:resolver_meta)).to be_truthy
			expect(filter_res[:resolver_meta][:choice_api_name]).to eq(choice1.api_name)
			expect(filter_res[:resolver_meta][:display_id]).to eq(choice1.display_id.to_s)

			resolved_filter_suc = Itil::BusinessObject::ImLegoFieldsHelper.resolve_filter_value(filter_res.dup.stringify_keys, InstanceManagement::Modules::TicketFieldConfiguration.new)
			expect(resolved_filter_suc.dig(:value)).to eq(choice1.display_id.to_s)

			# Ensure Exception resolver
			filter_res[:resolver_meta][:choice_api_name] = 'xyz'
			exp_resolved_filter = Itil::BusinessObject::ImLegoFieldsHelper.resolve_filter_value(filter_res.stringify_keys, InstanceManagement::Modules::TicketFieldConfiguration.new)
			expect(exp_resolved_filter.dig(:value)).to eq(choice1.display_id.to_s)

			# Ensure Exception transformer
			filter['value'] = 100
			exp_filter = Itil::BusinessObject::ImLegoFieldsHelper.transform_cond_value(lego_field, filter)
			expect(exp_filter[:resolver_meta].blank?).to be_truthy
			
		end

		it 'should transform and resolve workflow reader filters with catalog item fields - lookup' do
			lego_field = LegoEntityFaker.lego_entity_field(:auto_complete, {
				'source_id' => '-1',
				'field_type' => '1'
			})

			filter = {
				'name' => lego_field.name,
				'operator' => 'is',
				'value' => 1,
			}

			Itil::BusinessObject::ImLegoFieldsHelper.transform_cond_value(lego_field, filter.deep_dup)

			lego_field = LegoEntityFaker.lego_entity_field(:auto_complete, {
				'source_id' => '1',
				'field_type' => '1'
			})
			filter = Itil::BusinessObject::ImLegoFieldsHelper.transform_cond_value(lego_field, filter)

			expect(filter.key?(:resolver_meta)).to be_truthy
		end

		it 'should transform and resolve workflow reader filters with ticket fields - custom dependent dropdown invalid cases' do
      options = {}
      options[:field_choices] = [
          { 'label' => 'Australia', 'position' => '0', 'nested_options' => [
            { 'label' => 'New South Wales',
              'position' => '0',
              'nested_options' => [{ 'label' => 'Sydney', 'position' => '0' }] },
            { 'label' => 'Queensland',
              'position' => '0',
              'nested_options' => [{ 'label' => 'Brisbane', 'position' => '0' }] }
          ]}
      ]
			result = create_ticket_nested_field(options)
			lvl1_ticket_field = result[0]
			lvl2_ticket_field = lvl1_ticket_field.nested_fields.first
			lvl3_ticket_field = lvl1_ticket_field.nested_fields.last
			choice1 = lvl1_ticket_field.picklist_values.first
			choice2 = choice1.picklist_values.first
			choice3 = choice2.picklist_values.first

			filter = {
				'name' => lvl1_ticket_field.name,
				'operator' => 'is',
				'field_type' => 'nested_field',
				'value' => choice1.id,
				'rule_type' => 'nested_rule',
				'nested_rules' => [
					{
						'name' => lvl2_ticket_field.name,
						'value' => choice2.id,
						'column_name' => lvl2_ticket_field.name
					},
					{
						'name' => lvl3_ticket_field.name,
						'value' => choice3.id,
						'column_name' => lvl3_ticket_field.name
					}
				]
			}

			lego_field = LegoEntityFaker.lego_entity_field(:section, {
				'field_id' => lvl1_ticket_field.id,
				'source_id' => Itil::BusinessObject::BoConstants::DD_SOURCE_ID_BY_NAME[:ticket],
				'field_type' => Itil::BusinessObject::BoConstants::FIELD_OPTIONS_FIELD_TYPE[:dependent_dd]
			})

			choice1.delete
			choice2.delete
			filter = Itil::BusinessObject::ImLegoFieldsHelper.transform_cond_value(lego_field, filter)
			Itil::BusinessObject::ImLegoFieldsHelper.resolve_filter_value(filter.stringify_keys, InstanceManagement::Modules::TicketFieldConfiguration.new)

			lvl1_ticket_field.destroy
			filter['nested_rules'][0]['name'] = 'invalid'
			filter = Itil::BusinessObject::ImLegoFieldsHelper.transform_cond_value(lego_field, filter)
			resolved_filter = Itil::BusinessObject::ImLegoFieldsHelper.resolve_filter_value(filter.stringify_keys, InstanceManagement::Modules::TicketFieldConfiguration.new)

			expect(resolved_filter.key?(:resolver_meta)).to be_truthy
			lvl1_ticket_field.destroy
		end

		it 'should transform and resolve workflow reader filters with catalog item fields - dependent dropdown invalid cases' do
			category = create_service_category
			catalog_item = create_service_item_with_all_custom_fields(category.id)

			lvl1_sr_field = catalog_item.fields.find { |field| field.field_type.eql?('nested_field') }
			lvl2_sr_field = lvl1_sr_field.nested_fields.first
			lvl3_sr_field = lvl1_sr_field.nested_fields.last

			choice1 = lvl1_sr_field.choices.first
			choice2 = lvl2_sr_field.choices.first
			choice3 = lvl3_sr_field.choices.first

			filter = {
				'name' => lvl1_sr_field.name,
				'operator' => 'is',
				'field_type' => 'nested_field',
				'value' => choice1.id + '_invalid',
				'rule_type' => 'nested_rule',
				'nested_rules' => [
					{
						'name' => lvl2_sr_field.name,
						'value' => choice2.id + '_invalid',
						'column_name' => lvl2_sr_field.name
					},
					{
						'name' => lvl3_sr_field.name,
						'value' => choice3.id + '_invalid',
						'column_name' => lvl3_sr_field.name
					}
				]
			}

			lego_field = LegoEntityFaker.lego_entity_field(:section, {
				'catalog_item_id' => catalog_item.id,
				'field_id' => lvl1_sr_field.id,
				'source_id' => Itil::BusinessObject::BoConstants::DD_SOURCE_ID_BY_NAME[:service_item],
				'field_type' => Itil::BusinessObject::BoConstants::FIELD_OPTIONS_FIELD_TYPE[:dependent_dd]
			})

			transformed_filter = Itil::BusinessObject::ImLegoFieldsHelper.transform_cond_value(lego_field, filter.deep_dup)
			Itil::BusinessObject::ImLegoFieldsHelper.resolve_filter_value(transformed_filter.stringify_keys, InstanceManagement::Modules::TicketFieldConfiguration.new)

			filter['name'] = 'invalid'
			filter['nested_rules'][0]['name'] = 'invalid'
			filter['nested_rules'][1]['name'] = 'invalid'
			lego_field.field_options['field_id'] = 'invalid'
			transformed_filter = Itil::BusinessObject::ImLegoFieldsHelper.transform_cond_value(lego_field, filter.deep_dup)
			Itil::BusinessObject::ImLegoFieldsHelper.resolve_filter_value(transformed_filter.stringify_keys, InstanceManagement::Modules::TicketFieldConfiguration.new)

			catalog_item.destroy
			transformed_filter = Itil::BusinessObject::ImLegoFieldsHelper.transform_cond_value(lego_field, filter.deep_dup)
			resolved_filter = Itil::BusinessObject::ImLegoFieldsHelper.resolve_filter_value(transformed_filter.stringify_keys, InstanceManagement::Modules::TicketFieldConfiguration.new)

			expect(resolved_filter.key?(:resolver_meta)).to be_truthy
			category.destroy
		end

		it 'should test negative cases in the methods' do
			lego_field = LegoEntityFaker.lego_entity_field(:auto_complete, {
				'source_id' => '-1',
			})

			Itil::BusinessObject::ImLegoFieldsHelper.transform_cond_value(nil, {})
			Itil::BusinessObject::ImLegoFieldsHelper.fetch_transformer_meta(lego_field, '1', [])
			Itil::BusinessObject::ImLegoFieldsHelper.dropdown_field_transformer_meta(lego_field.field_options, '1', [])
			result = Itil::BusinessObject::ImLegoFieldsHelper.resolve_filter_value({
				'resolver_meta' => {
					'catalog_mod_name' => 'Catalog::Item',
					'catalog_data_id' => Catalog::Item.all.ids.max + 1
				}
			}, InstanceManagement::Modules::TicketFieldConfiguration.new)

			expect(result.key?(:resolver_meta)).to be_truthy
		end

		it 'should calculate dependency in method transform_cond_value' do
			dropdown_field = create_dropdown_field
			choice1 = dropdown_field.picklist_values.first

			filter = {
				'name' => dropdown_field.name,
				'operator' => 'is',
				'value' => choice1.id,
			}

			lego_field = LegoEntityFaker.lego_entity_field(:section, {
				'field_id' => dropdown_field.id,
				'source_id' => Itil::BusinessObject::BoConstants::DD_SOURCE_ID_BY_NAME[:ticket],
				'field_type' => Itil::BusinessObject::BoConstants::FIELD_OPTIONS_FIELD_TYPE[:drop_down]
			})

			filter, dependency_hash = Itil::BusinessObject::ImLegoFieldsHelper.transform_cond_value(lego_field, filter, true)

			expect(dependency_hash).to be_truthy
		end

		it 'should notcalculate dependency in method transform_cond_value' do
			filter, dependency_hash = Itil::BusinessObject::ImLegoFieldsHelper.transform_cond_value(nil, {}, true)
			expect(dependency_hash.size).to eql(0)
		end

		it 'should handle is_empty and is_not_empty operators with blank value for dropdown fields' do
			dropdown_field = create_dropdown_field

			lego_field = LegoEntityFaker.lego_entity_field(:section, {
				'field_id' => dropdown_field.id,
				'source_id' => Itil::BusinessObject::BoConstants::DD_SOURCE_ID_BY_NAME[:ticket],
				'field_type' => Itil::BusinessObject::BoConstants::FIELD_OPTIONS_FIELD_TYPE[:drop_down]
			})

			%w[is_empty is_not_empty].each do |operator|
				filter = {
					'name' => dropdown_field.name,
					'operator' => operator,
					'value' => nil
				}

				result = Itil::BusinessObject::ImLegoFieldsHelper.transform_cond_value(lego_field, filter.dup, true)

				expect(result).to be_a(Array)
				transformed_filter, dependency_hash = result
				expect(transformed_filter[:name_api_name]).to eq(lego_field.entity_api_name)
				expect(transformed_filter[:name_module_type]).to be_present
				expect(transformed_filter.key?(:resolver_meta)).to be_falsey
				expect(dependency_hash).to include(lego_field)
			end
		end

		it 'sets lego_field_partially_completed on is_empty / is_not_empty with blank value when option is passed' do
			dropdown_field = create_dropdown_field
			lego_field = LegoEntityFaker.lego_entity_field(:section, {
				'field_id' => dropdown_field.id,
				'source_id' => Itil::BusinessObject::BoConstants::DD_SOURCE_ID_BY_NAME[:ticket],
				'field_type' => Itil::BusinessObject::BoConstants::FIELD_OPTIONS_FIELD_TYPE[:drop_down]
			})

			filter = {
				'name' => dropdown_field.name,
				'operator' => 'is_empty',
				'value' => nil
			}

			transformed, dependency_hash = Itil::BusinessObject::ImLegoFieldsHelper.transform_cond_value(
				lego_field, filter.dup, true, lego_field_partially_completed: true
			)

			expect(transformed[:lego_field_partially_completed]).to eq(true)
			expect(dependency_hash).to include(lego_field)

			single = Itil::BusinessObject::ImLegoFieldsHelper.transform_cond_value(
				lego_field, filter.dup, false, lego_field_partially_completed: false
			)

			expect(single).not_to be_a(Array)
			expect(single[:lego_field_partially_completed]).to eq(false)
		end

		it 'should add dependencies on transforming condition values' do
			p = Helpdesk::PicklistValue.order('id').first
			m = {mod_name: 'Helpdesk::PicklistValue', attr_key: :id, data_id: [p.id.to_s], field_type: :custom_dropdown, source: :ticket}

			m1 = Itil::BusinessObject::ImLegoFieldsHelper.model_field_meta(m, false, [])

			expect(m1[:data_id]).to eql([p.api_name])
		end

		it 'should transform status values in workflow reader nodes' do
			sf = @account.ticket_fields.find_by(field_type: 'default_status')
			s1 = @account.ticket_statuses.where(is_default: true).reorder('status_id').limit(1).first
			s2 = @account.ticket_statuses.where(is_default: true).reorder('status_id').limit(1).offset(1).first
			n = Faker::Lorem.characters(number: 15)
			lf = Lego::LegoEntityField.new
			lf.field_options = {'field_id' => sf.id.to_s, 'source_id' => '0', 'field_type' => '2', 'dropdown_mod_name' => 'ticket_status'}
			cona = {'name' => Faker::Lorem.characters(number: 15), 'operator' => 'is', 'value' => s1.status_id.to_s}
			conb = {'name' => Faker::Lorem.characters(number: 15), 'operator' => 'is', 'value' => [s1.status_id.to_s, s2.status_id.to_s]}

			con1, dependency_hash1 = Itil::BusinessObject::ImLegoFieldsHelper.transform_cond_value(lf, cona, true)
			con2, dependency_hash2 = Itil::BusinessObject::ImLegoFieldsHelper.transform_cond_value(lf, conb, true)

			expect(dependency_hash1.detect { |i| i.class.name == s1.class.name }).to be_truthy
			expect(con1['value']).to eql(s1.api_name)

			expect(dependency_hash2.select { |i| i.class.name == s1.class.name }.size).to eql(2)
			expect(con2['value']).to match_array([s1.api_name, s2.api_name])
		end

		it 'should resolve status values in workflow reader nodes' do
			s1 = @account.ticket_statuses.where(is_default: true).reorder('status_id').limit(1).first
			change_status_field = @account.change_fields.find_by(field_type: 'default_status')
			skip 'default change status field not present' unless change_status_field

			allow(@account).to receive(:change_sla_policy_enabled?).and_return(false)
			while change_status_field.itil_statuses.count < 2
				next_status_id = (change_status_field.itil_statuses.maximum(:status_id) || 0) + 1
				change_status_field.itil_statuses.create!(
					name: "ImLegoHelperSpec #{SecureRandom.hex(6)}",
					position: next_status_id,
					status_id: next_status_id,
					account_id: @account.id,
					custom_field_type: 'Itil::ChangeField',
					is_default: false
				)
			end
			s2, s3 = change_status_field.itil_statuses.reorder(:status_id).limit(2).to_a

			cfg = InstanceManagement::Modules::TicketEventWorkflowConfiguration.new
			n = Faker::Number.number(digits: 5)
			u = Faker::Lorem.characters(number: 15)
			mn = InstanceManagement::Utils.apply_not_transformed_mark(n)
			cona =  {'name' => Faker::Lorem.characters(number: 15), 'operator' => 'is', 'value' => s1.api_name, 'resolver_meta' => 
			  {mod_name: 'Helpdesk::TicketStatus', attr_key: 'status_id', data_id: s1.api_name, field_type: 'custom_dropdown', status_type: 'Helpdesk::TicketField', source: 'ticket'}}
			conb =  {'name' => Faker::Lorem.characters(number: 15), 'operator' => 'is', 'value' => mn, 'resolver_meta' => 
			  {mod_name: 'Helpdesk::TicketStatus', attr_key: 'status_id', data_id: mn, field_type: 'custom_dropdown', status_type: 'Helpdesk::TicketField', source: 'ticket'}}
			conc =  {'name' => Faker::Lorem.characters(number: 15), 'operator' => 'is', 'value' => u, 'resolver_meta' => 
			  {mod_name: 'Helpdesk::TicketStatus', attr_key: 'status_id', data_id: u, field_type: 'custom_dropdown', status_type: 'Helpdesk::TicketField', source: 'ticket'}}
			cond =  {'name' => Faker::Lorem.characters(number: 15), 'operator' => 'is', 'value' => [s2.api_name, s3.api_name], 'resolver_meta' => 
			  {mod_name: 'Itil::Status', attr_key: 'status_id', data_id: [s2.api_name, s3.api_name, u], field_type: 'custom_dropdown', status_type: 'Itil::ChangeField', source: 'change'}}

			allow(cfg).to receive(:selective_sync?).and_return(false)

			con1 = Itil::BusinessObject::ImLegoFieldsHelper.resolve_filter_value(cona, cfg)
			con2 = Itil::BusinessObject::ImLegoFieldsHelper.resolve_filter_value(conb, cfg)
			con3 = Itil::BusinessObject::ImLegoFieldsHelper.resolve_filter_value(conc, cfg)
			con4 = Itil::BusinessObject::ImLegoFieldsHelper.resolve_filter_value(cond, cfg)

			expect(con1[:value]).to eql(s1.status_id.to_s)
			expect(con2[:value]).to eql(n.to_s)
			expect(con3[:value]).to eql(u)
			expect(con4[:value]).to match_array([s2.status_id.to_s, s3.status_id.to_s, u])

			cf = @account.ticket_fields.find_by(field_type: 'default_category')
			lf = Lego::LegoEntityField.new
			fo = {'field_id' => cf.id.to_s, 'source_id' => '0', 'field_type' => '4', 'dropdown_mod_name' => 'default_category'}
			lf.field_options = fo
			v = Faker::Lorem.characters(number: 15)
			dh = []

			allow(Itil::BusinessObject::ImLegoFieldsHelper).to receive(:dropdown_field_transformer_meta).and_call_original

			out = Itil::BusinessObject::ImLegoFieldsHelper.fetch_transformer_meta(lf, v, dh)

			expect(out.try(:fetch, :mod_name)).to eql('Itil::SharedPicklistValue')
			expect(Itil::BusinessObject::ImLegoFieldsHelper).to have_received(:dropdown_field_transformer_meta).with(fo, v, dh)
		end

		it 'should validate the resolve_api_names' do
			value = [Account.current.users.find_by(helpdesk_agent: 1).api_name]

			meta = {
				mod_name: 'User',
				data_id: value,
				field_type: :auto_complete
			}

			Itil::BusinessObject::ImLegoFieldsHelper.instance_configuration = InstanceManagement::Modules::TicketFieldConfiguration.new
			result = Itil::BusinessObject::ImLegoFieldsHelper.resolve_api_names(meta.deep_dup)

			expect(result[:data_id].first).to eq(meta[:data_id].first)
		end

		it 'returns meta unchanged from resolve_api_names when data_id is blank' do
			Itil::BusinessObject::ImLegoFieldsHelper.instance_configuration = InstanceManagement::Modules::TicketFieldConfiguration.new
			meta = { mod_name: 'User', data_id: nil, field_type: :auto_complete }

			result = Itil::BusinessObject::ImLegoFieldsHelper.resolve_api_names(meta)

			expect(result[:data_id]).to be_nil
			expect(result[:mod_name]).to eq('User')
		end

		it 'should transform and resolve default change type field correctly' do
			# Create a mock field with default_change_type
			field = double('Field', field_type: 'default_change_type')
			source = :change
			value = '123'

			# Call the method
			result = Itil::BusinessObject::ImLegoFieldsHelper.tcpr_transformer_meta(field, source, value)

			# Verify the expected transformations
			expect(result[:mod_name]).to eq('Itil::ChangeField')
			expect(result[:attr_key]).to eq(:id)
			expect(result[:data_id]).to eq(value)
			expect(result[:field_type]).to eq(:custom_dropdown)
			expect(result[:source]).to eq(source)
			expect(result[:attr_type]).to eq('default_change_type')
		end

		it 'should handle nil field for default change type transformation' do
			# Test with nil field
			result = Itil::BusinessObject::ImLegoFieldsHelper.tcpr_transformer_meta(nil, :change, '123')

			# Should return empty hash when field is nil
			expect(result).to eq({})
		end

		it 'should handle multiple values for default change type field' do
			# Create a mock field with default_change_type
			field = double('Field', field_type: 'default_change_type')
			source = :change
			values = %w[123 456 789]

			# Call the method
			result = Itil::BusinessObject::ImLegoFieldsHelper.tcpr_transformer_meta(field, source, values)

			# Verify the expected transformations
			expect(result[:mod_name]).to eq('Itil::ChangeField')
			expect(result[:attr_key]).to eq(:id)
			expect(result[:data_id]).to eq(values)
			expect(result[:field_type]).to eq(:custom_dropdown)
			expect(result[:source]).to eq(source)
			expect(result[:attr_type]).to eq('default_change_type')
		end

		it 'should maintain consistent behavior for default change type with empty value' do
			field = double('Field', field_type: 'default_change_type')
			source = :change
			value = ''  # Empty value

			# Call the method
			result = Itil::BusinessObject::ImLegoFieldsHelper.tcpr_transformer_meta(field, source, value)

			# Verify the expected transformations
			expect(result[:mod_name]).to eq('Itil::ChangeField')
			expect(result[:attr_key]).to eq(:id)
			expect(result[:data_id]).to eq(value)
			expect(result[:field_type]).to eq(:custom_dropdown)
			expect(result[:source]).to eq(source)
			expect(result[:attr_type]).to eq('default_change_type')
		end

		context 'model_field_meta method' do
			before do
				@picklist_value = FactoryBot.build(:itil_picklist_value, display_id: 1, pickable_id: -1, pickable_type: 'default_change_type', position: 1, value: 'sample', account_id: @account.id)
				@picklist_value.id=123
				# allow(Object).to receive(:const_get).with('Itil::PicklistValue').and_return(Itil::PicklistValue)
				allow(Itil::BusinessObject::ImLegoFieldsHelper).to receive(:resolve_api_names)
				allow(Itil::PicklistValue).to receive(:find_by).with(id: @picklist_value.id).and_return(@picklist_value)
			end

			it 'should add dependency for default_change_type when resolve is false' do
				# Create a change field
				# change_field = create(:itil_change_field, field_type: 'default_change_type')
				change_field = FactoryBot.build(:itil_change_field.to_sym, label: SafeCustomFieldLabel.generate, active: true,
																				description: Faker::Lorem.sentence(word_count: 2), type: "Itil::ChangeField", name: 'sample_field1',
																				field_type: "custom_multi_lookup", account_id: Account.current.id, column_name: "mscf_1" )
				allow(Object).to receive(:const_get).with('Itil::ChangeField').and_return(Itil::ChangeField)
				allow(Itil::ChangeField).to receive(:find_by).with(field_type: 'default_change_type').and_return(change_field)
				meta = {
					mod_name: 'Itil::ChangeField',
					data_id: '123',
					attr_type: 'default_change_type'
				}
				dependency_hash = []

				# Call method with resolve false
				result = Itil::BusinessObject::ImLegoFieldsHelper.model_field_meta(meta, false, dependency_hash)

				# Verify dependency is added and meta is unchanged
				expect(dependency_hash).to include(change_field)
				expect(result[:data_id]).to eq('123')
			end

			it 'should handle missing change field for default_change_type when resolve is false' do
				meta = {
					mod_name: 'Itil::ChangeField',
					data_id: '1234',
					attr_type: 'default_change_type'
				}
				dependency_hash = []

				# Delete any existing default_change_type fields
				Itil::ChangeField.where(field_type: 'default_change_type').delete_all

				# Call method with resolve false
				result = Itil::BusinessObject::ImLegoFieldsHelper.model_field_meta(meta, false, dependency_hash)

				# Verify dependency_hash is unchanged and meta is unchanged
				expect(dependency_hash).to be_empty
				expect(result[:data_id]).to eq('1234')
			end
		end
	end
end
# rubocop:enable all
