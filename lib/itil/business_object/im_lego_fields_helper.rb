# frozen_string_literal: true
# rubocop:disable all

class Itil::BusinessObject::ImLegoFieldsHelper
	class << self
		include Itil::BusinessObject::BoConstants
		attr_accessor :instance_configuration

		BLANK_VALUE = '--'

		VALUE_BLANK_OPERATORS = %w[is_empty is_not_empty].freeze

		def transform_cond_value(lego_field, cond, dep_required = false, **options)
			dependency_hash = []

			return cond, dependency_hash if lego_field.blank? && dep_required
			return cond if lego_field.blank?

			# For "is_empty" and "is_not_empty" operators, value is not required - skip value transformation
			value_blank_operator = cond['operator'].to_s.in?(VALUE_BLANK_OPERATORS)
			value_blank = cond['value'].blank?
			if value_blank_operator && value_blank
				cond[:name_api_name] = lego_field.entity_api_name
				cond[:name_module_type] = lego_field.config_module_type
				cond[:lego_field_partially_completed] = options[:lego_field_partially_completed] if options.key?(:lego_field_partially_completed)
				dependency_hash << lego_field
				return dep_required ? [cond, dependency_hash] : cond
			end

			transformer_meta = fetch_transformer_meta(lego_field, cond['value'], dependency_hash)
			resolved_meta = read_and_convert_trans_meta(transformer_meta.deep_dup, cond, dependency_hash)
			cond[:resolver_meta] = resolved_meta.symbolize_keys
			cond[:name_api_name] = lego_field.entity_api_name
			cond[:name_module_type] = lego_field.config_module_type
			cond[:lego_field_partially_completed] = options[:lego_field_partially_completed] if options.key?(:lego_field_partially_completed)
			dependency_hash << lego_field
			dep_required ? [cond, dependency_hash] : cond
		end

		def formserv_field_meta(meta, field, resolve, dependency_hash)
			return if field.blank?
			meta[:item_field_id] = field.safe_send(:entity_api_name)
			sattr_key = resolve ? :api_name : :id
			tattr_key = resolve ? :id : :api_name
			if meta[:data_id].is_a?(Array)
				choices_mapper = field.choices.select { |choice| choice.safe_send(sattr_key).to_s.in?(meta[:data_id]) }
				choices_mapper = choices_mapper.map { |choice| [choice.safe_send(sattr_key).to_s, choice.safe_send(tattr_key).to_s] }.to_h
				meta[:data_id] = meta[:data_id].map { |choice| choices_mapper[choice.to_s] || choice }
			else
				meta[:data_id] = field.choices.find { |choice| choice.safe_send(sattr_key).to_s.eql?(meta[:data_id]) }&.safe_send(tattr_key) || meta[:data_id]
			end
			dependency_hash << field
			meta
		end

		def model_field_meta(meta, resolve, dependency_hash)
			query_hsh = { account_id: Account.current.id }
			sattr_key = resolve ? :api_name : (meta[:attr_key] || :id)
			tattr_key = resolve ? (meta[:attr_key] || :id) : :api_name
			query_hsh[sattr_key] = meta[:data_id].dup
			query_hsh[:field_type] = Helpdesk::TicketSource::FIELD_TYPE[:ticket_source] if meta[:mod_name].eql?('Helpdesk::TicketSource')
			query_hsh[:deleted] = false if meta[:mod_name].eql?('Cmdb::ConfigItem')
			resolve_api_names(meta) if resolve && !meta[:attr_type].eql?('default_change_type')
			is_dep = [:auto_complete, :custom_dropdown].include?(meta[:field_type])
			if meta[:data_id].is_a?(Array)
				model_objects = Object.const_get(meta[:mod_name]).where(query_hsh)
				api_name_mapper = model_objects.pluck(sattr_key, tattr_key).to_h
				api_name_mapper.stringify_keys!
				meta[:data_id] = meta[:data_id].map { |value| (api_name_mapper[value] || value).to_s }
				is_dep && model_objects.present? && dependency_hash.concat(model_objects.to_a)
			else
				puts "mod_name ::#{meta[:mod_name].inspect}, query_hsh:: #{query_hsh.inspect} ";
				puts "Workspace.current ::#{Workspace.current.inspect}";

				if meta[:attr_type].eql?('default_change_type') && !resolve
					field = Object.const_get(meta[:mod_name]).find_by(field_type: meta[:attr_type])
					dependency_hash << field if field.present?
				else
					model_obj = Object.const_get(meta[:mod_name])
					query_hsh[:deleted] = false if model_obj.new.respond_to?(:deleted)
					model_data = model_obj.find_by(query_hsh)
					is_dep && (dependency_hash << model_data)
					if is_dep && model_data.blank?
					  module_type = model_obj.new.safe_send(:configuration_name)
					  Workspace.current.skip_resolve_api_name(module_type, meta[:data_id])
					end
					meta[:data_id] = model_data.present? ? model_data.safe_send(tattr_key).to_s : meta[:data_id]
				end
			end
			meta
		end

		def transform_status_values(meta, cond, dependency_hash)
			cond.key?('parent_value') && (return meta)
			qr = {
				account_id: Account.current.id,
				status_id: meta[:data_id]
			}
			(meta[:source] != :ticket) && (qr[:custom_field_type] = meta[:status_type])
			m = Object.const_get(meta[:mod_name]).where(qr).index_by(&:status_id).stringify_keys
			if meta[:data_id].is_a?(Array)
				meta[:data_id].map! do |v|
					vs = v.to_s
					m.key?(vs) || (next InstanceManagement::Utils.apply_not_transformed_mark(vs))
					dependency_hash << m[vs]
					m[vs].api_name
				end
			else
				v = meta[:data_id]
				vs = v.to_s
				m.key?(vs) || (meta[:data_id] = InstanceManagement::Utils.apply_not_transformed_mark(vs)) && (return meta)
				meta[:data_id] = m[vs].api_name
				dependency_hash << m[vs]
			end
			meta
		end

		def resolve_status_values(meta, cond, instance_configuration)
			cond.key?('parent_value') && (return meta)
			cn = nil
			if meta[:source] == 'ticket'
				cn = 'TicketStatusChoiceConfiguration'
			else
				cnm = {
					'change' => 'ChangeFieldStatusConfiguration',
					'problem' => 'ProblemFieldStatusConfiguration',
					'release' => 'ReleaseFieldStatusConfiguration',
				}
				cn = cnm[meta[:source]]
			end
			if meta[:data_id].is_a?(Array)
				rs = []
				meta[:data_id].map! do |v|
					v, ok = InstanceManagement::Utils.test_resolve_static_field(v)
					ok || (rs << v)
					v
				end
				qr = {account_id: Account.current.id, api_name: rs}
				(meta[:source] != 'ticket') && (qr[:custom_field_type] = meta[:status_type])
				m = Object.const_get(meta[:mod_name]).where(qr).pluck(:api_name, :status_id).to_h
				meta[:data_id].map! do |v|
					vs = v.to_s
					rs.include?(vs) || (next vs)
					m.key?(vs) && (next m[vs].to_s)
					e = InstanceManagement::Exceptions::MissingDependencyException.new('Missing Configuration', Workspace.current.api_name, cn, vs)
					instance_configuration.safe_send(:selective_sync?) && (raise e)
					v
				end
			else
				meta[:data_id], ok = InstanceManagement::Utils.test_resolve_static_field(meta[:data_id])
				if ok
					cond.dig('resolver_meta', :data_id) && (cond['resolver_meta'][:data_id] = meta[:data_id])
					return meta
				end

				qr = {account_id: Account.current.id, api_name: meta[:data_id]}
				(meta[:source] != 'ticket') && (qr[:custom_field_type] = meta[:status_type])

				st = Object.const_get(meta[:mod_name]).find_by(qr)
				st && (meta[:data_id] = st.status_id.to_s) && (return meta)

				e = InstanceManagement::Exceptions::MissingDependencyException.new('Missing Configuration', Workspace.current.api_name, cn, meta[:data_id])
				instance_configuration.safe_send(:selective_sync?) && (raise e)
			end
			meta
		end

		def read_and_convert_trans_meta(meta, cond, dependency_hash)
			return {} if meta.blank?
			query_hsh = { account_id: Account.current.id }
			if meta.key?(:catalog_mod_name)
				query_hsh[:id] = meta[:catalog_data_id]
				item = Object.const_get(meta[:catalog_mod_name]).find_by(query_hsh)
				return meta if item.blank?
				meta[:catalog_data_id] = item.safe_send(:entity_api_name)
				field = item.flat_fields.find { |field| field.id.eql?(meta[:item_field_id]) }
				formserv_field_meta(meta, field, false, dependency_hash)
			else
				sf = %w(Helpdesk::TicketStatus Itil::Status).include?(meta[:mod_name])
				(sf && transform_status_values(meta, cond, dependency_hash)) || model_field_meta(meta, false, dependency_hash)
			end
			cond['value'] = meta[:data_id]
			convert_nested_field(cond, meta, item)
			meta
		end

		def convert_nested_field(cond, meta, item)
			return if cond['nested_rules'].blank?

			query_hsh = { account_id: Account.current.id }
			cond['nested_rules'].map! do |nest_rule|
				nest_rule.stringify_keys!
				if meta.key?(:catalog_mod_name)
					field = item.flat_fields.find { |field| field.name.eql?(nest_rule['name']) }
					if field.present?
						nest_rule['name'] = nest_rule['column_name'] = field.safe_send(:entity_api_name)
						nest_rule['value'] = field.choices.find { |choice| choice.id.eql?(nest_rule['value']) }&.safe_send(:entity_api_name) || nest_rule['value']
					end
				else
					field = Account.current.safe_send("all_#{meta[:source]}_fields_from_cache").find { |field| field.name.eql?(nest_rule['name']) }
					nest_rule['name'] = nest_rule['column_name'] = field.safe_send(:entity_api_name) if field.present?
					query_hsh[(meta[:attr_key] || :id)] = nest_rule['value']
					nest_rule['value'] = Object.const_get(meta[:mod_name]).find_by(query_hsh)&.safe_send(:entity_api_name) || nest_rule['value']
				end
				nest_rule
			end
		end

		def resolve_filter_value(cond, instance_configuration)
			dependency_hash = []
			self.instance_configuration = instance_configuration
			if cond['name_module_type'].present?
				instance_configuration.safe_send(:resolve, cond['name_module_type'], cond['name_api_name'], save_partially_completed: cond['lego_field_partially_completed'])
			end
			return cond.deep_symbolize_keys if cond['resolver_meta'].blank?
			meta = cond['resolver_meta'].symbolize_keys

			if meta.key?(:catalog_mod_name)
				query_hsh = { account_id: Account.current.id }
				query_hsh[:id] = instance_configuration.safe_send(:resolve, :CatalogItemConfiguration, meta[:catalog_data_id], save_partially_completed: true)
				item = Object.const_get(meta[:catalog_mod_name]).find_by(query_hsh)
				return cond.deep_symbolize_keys if item.blank?
				field = item.flat_fields.find { |field| field.safe_send(:entity_api_name).eql?(meta[:item_field_id]) }
				formserv_field_meta(meta, field, true, dependency_hash)
			elsif meta.key?(:mod_name) && meta.key?(:mod_api_name) && meta.key?(:choice_api_name)
				begin
					field = Object.const_get(meta[:mod_name]).find_by(api_name: meta[:mod_api_name])
					choice = field.custom_field_choices.find_by(api_name: meta[:choice_api_name])
					cond['value'] = choice.display_id.to_s
				rescue => e
					Rails.logger.error("ContactField Not Found api_name: #{meta[:mod_api_name]} choice_api_name: #{meta[:choice_api_name]} \n #{e.message} \n#{e.backtrace.join("\n")}")
					cond['value'] = meta[:display_id]
				ensure
					cond.delete('resolver_meta')
					return cond.deep_symbolize_keys
				end
			else
				sf = %w(Helpdesk::TicketStatus Itil::Status).include?(meta[:mod_name])
				meta = (sf && resolve_status_values(meta, cond, instance_configuration)) || model_field_meta(meta, true, dependency_hash)
			end
			cond['value'] = meta[:data_id] || cond['value']
			resolve_nested_fields(cond, meta, item, dependency_hash)
			cond.deep_symbolize_keys
		end

		def resolve_api_names(meta)
			Rails.logger.info "meta:: #{meta.inspect}"
			return meta if meta[:data_id].blank?

			module_type = fetch_configuration_name(meta[:mod_name], meta[:source])
			if meta[:data_id].is_a?(Array)
				meta[:data_id].each do |api_name|
					instance_configuration.safe_send(:resolve, module_type, api_name)
				end
			else
				instance_configuration.safe_send(:resolve, module_type, meta[:data_id])
			end
			meta
		end

		def resolve_nested_fields(cond, meta, item, dependency_hash)
			return cond.deep_symbolize_keys if cond['nested_rules'].blank?
			query_hsh = { account_id: Account.current.id }

			cond['nested_rules'].map! do |nest_rule|
				nest_rule.stringify_keys!
				if meta.key?(:catalog_mod_name)
					field = item.flat_fields.find { |field| field.safe_send(:entity_api_name).eql?(nest_rule['name']) }
					if field.present?
						nest_rule['name'] = nest_rule['column_name'] = field.name
						nest_rule['value'] = field.choices.find { |choice| choice.safe_send(:entity_api_name).eql?(nest_rule['value']) }&.id&.to_s || nest_rule['value']
					end
				else
					field = Account.current.safe_send("all_#{meta[:source]}_fields_from_cache").find { |field| field.safe_send(:entity_api_name).eql?(nest_rule['name']) }
					nest_rule['name'] = nest_rule['column_name'] = field.name if field.present?
					Rails.logger.info "meta nested:: #{meta.inspect}"
					unless nest_rule['value'].eql?(BLANK_VALUE)
						resolved_id = instance_configuration.safe_send(:resolve, fetch_configuration_name(meta[:mod_name], meta[:source]), nest_rule['value'])
						if meta[:attr_key].present? && resolved_id.present?
							query_hsh[:id] = resolved_id
							model_data = Object.const_get(meta[:mod_name]).find_by(query_hsh)
							dependency_hash << model_data
							resolved_id = model_data&.safe_send(meta[:attr_key])
						end
					end
					nest_rule['value'] = resolved_id&.to_s || nest_rule['value']
				end
				nest_rule
			end
			cond.deep_symbolize_keys
		end

		def fetch_configuration_name(module_name, module_source)
			Rails.logger.info "module_name:: #{module_name}"
			Rails.logger.info "module_source:: #{module_source}"
			module_type = nil
			case module_name
			when 'Itil::PicklistValue'
				case module_source
				when 'release'
					module_type = :ReleasePicklistConfiguration
				when 'change'
					module_type = :ChangePicklistConfiguration
				when 'problem'
					module_type = :ProblemPicklistConfiguration
				else
					module_type = module_name.constantize.new.safe_send(:configuration_name)
				end
			else
				module_type = module_name.constantize.new.safe_send(:configuration_name)
			end
			module_type
		end

		def fetch_transformer_meta(lego_field, value, dependency_hash)
			field_options = lego_field.field_options
			source_id = field_options['source_id'].to_i
			field_type = field_options['field_type'].to_i
			transformer_meta = {}
			case field_type
			when FIELD_OPTIONS_FIELD_TYPE[:auto_complete]
				unless source_id.eql?(LOOKUP_ID_BY_NAME[:custom_object])
					source = LOOKUP_MOD_BY_ID[source_id]
					source = 'Itil::Cab' if LOOKUP_ID_BY_NAME[:cab].eql?(source_id)
					transformer_meta = {
						mod_name: source,
						data_id: value,
						field_type: :auto_complete
					}
				end
			when FIELD_OPTIONS_FIELD_TYPE[:drop_down]
				transformer_meta = dropdown_field_transformer_meta(field_options, value, dependency_hash)
			when FIELD_OPTIONS_FIELD_TYPE[:dependent_dd]
				transformer_meta = dropdown_field_transformer_meta(field_options, value, dependency_hash)
				transformer_meta[:dd_dropdown] = true if transformer_meta.present?
			when FIELD_OPTIONS_FIELD_TYPE[:category_dep_dd]
				transformer_meta = dropdown_field_transformer_meta(field_options, value, dependency_hash)
				transformer_meta[:mod_name] = 'Itil::SharedPicklistValue'
				transformer_meta[:cat_dd_dropdowm] = true if transformer_meta.present?
			end
			transformer_meta
		end

		def dropdown_field_transformer_meta(field_options, value, dependency_hash)
			source = DD_SOURCE_NAME_BY_ID[field_options['source_id'].to_i]
			field_id = field_options['field_id']
			case source
			when :ticket, :change, :problem, :release
				field = Workspace.current.safe_send("#{source}_fields").find_by(id: field_id)
				tcpr_transformer_meta(field, source, value)
			when :service_item
				item = Workspace.current.catalog_items.find_by(id: field_options['catalog_item_id'])
				{
					catalog_mod_name: 'Catalog::Item',
					catalog_data_id: field_options['catalog_item_id'],
					item_field_id: field_id,
					data_id: value,
					source: source
				}
			when :requester
				begin
					field = DD_FIELD_MOD_BY_ID[field_options['source_id'].to_i].constantize.
						find_by(id: field_options["field_id"])
					choice = field.custom_field_choices.find_by(display_id: value.to_i)
					dependency_hash << choice
					{
						mod_name: DD_FIELD_MOD_BY_ID[field_options['source_id'].to_i],
						mod_api_name: field.api_name,
						choice_api_name: choice.api_name,
						display_id: value
					}
				rescue => e
					Rails.logger.error("Contact Field id: #{field_options["field_id"]} choice_display_id: #{value} \n #{e.message} \n#{e.backtrace.join("\n")}")
					nil
				end
			end
		end

		def tcpr_transformer_meta(field, source, value)
			return {} if field.blank?
			status_type = nil
			mod_name = source.eql?(:ticket) ? 'Helpdesk::PicklistValue' : 'Itil::PicklistValue'
			attr_key = :display_id
			if field.field_type.eql?('default_category')
				mod_name = 'Itil::SharedPicklistValue'
			elsif field.field_type.eql?('default_source')
				attr_key = :choice_id
				mod_name = 'Helpdesk::TicketSource'
			elsif field.field_type.eql?('default_status')
				status_type = field.class.name
				((source == :ticket) && (mod_name = 'Helpdesk::TicketStatus')) || (mod_name = 'Itil::Status')
				attr_key = :status_id
			elsif field.field_type.eql?('default_ticket_type')
				attr_key = :id
			elsif field.field_type.eql?('default_change_type')
				attr_key = :id
				mod_name = 'Itil::ChangeField'
			elsif field.picklist_values.blank? && !field.field_type.eql?('default_category')
				return {}
			end
			{
				mod_name: mod_name,
				attr_key: attr_key,
				data_id: value,
				field_type: :custom_dropdown,
				status_type: status_type,
				source: source,
				attr_type: field.field_type
			}
		end

	end
end
# rubocop:enable all
