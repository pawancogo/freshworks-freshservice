module Itil::TicketVaControllerMethods

	def fetch_mod_custom_fields
			res = ActiveSupport::JSON.encode(send("#{params[:mod]}_custom_fields")) if params[:mod].eql?('catalog_item'.freeze)
			render :json => res
	end

	private 
		def catalog_item_custom_fields
			item = current_account.catalog_items.active.visible.find_by(id: params[:mod_id]) if params[:mod_id]
			return [] unless item
			add_itil_custom_filters(default_item_filters, item.non_date_fields)
		end

		def default_item_filters
			[
				{ :name => -1, :value => t('click_to_select_filter') },
				{ :name => "cost", :value => t('catalog.item.cost'), :place_holder => t('catalog.item.cost'),:domtype => "number", 
					:operatortype => 'hours', :field_type => "cost" },
				{ :name => "delivery_time", :value => t('catalog.category.item.estimated_delivery'), :field_type => "delivery_time", 
						:place_holder => t('itil.hrs').downcase, :operatortype => 'hours', :domtype => "number" },
				{ :name => "quantity", :value => t('catalog.service_request.form.quantity'), :domtype => "number", 
							:operatortype => 'hours', :place_holder => t('catalog.service_request.form.quantity'), :field_type => "quantity" }
			]
		end

		def decode_and_symbolize_keys(conds)
			ActiveSupport::JSON.decode(conds).map(&:symbolize_keys!)
		end

		def edit_subconditions_data(filter_data)
			if filter_data.present?
				filter_data.select { |f| f['subconditions'].present? }.each { |filter|
					# filter['subconditions'].keys might have deleted item ids
					keys = current_account.catalog_items.active.where(id: filter['subconditions'].keys).select(:id).map{ |i| "#{i.id}" }
					subconditions = Catalog::Item.non_date_fields(current_account, keys)
					keys.each { |key|
						subconditions[key] = {
							'edit_data' => filter['subconditions'][key],
							'choices' => add_itil_custom_filters(default_item_filters, (subconditions[key]|| []))
						}
					}
					filter.merge!({"subconditions" => subconditions})
				}
			end
		end

		def decode_subconditions(hash)
			hash['subconditions'].each { |key,value|
				hash['subconditions'].delete(key) && next if value.blank?
				value = ActiveSupport::JSON.decode(value)
				value.each do |sc|
					sc.symbolize_keys!
					sc[:nested_rules] = decode_and_symbolize_keys(sc[:nested_rules]) if sc[:nested_rules]
				end
				hash['subconditions'][key] = value
			}
			hash.delete('subconditions') if hash['subconditions'].blank?
		end
	end
