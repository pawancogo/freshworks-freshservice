# frozen_string_literal: true

class Itil::AssetPlan < ApplicationRecord
	self.table_name = "itil_asset_plans"

	validates_presence_of :name
	validates_uniqueness_of :name

  V1_PACKET_SIZES = [100, 300, 500, 1000, 2000, 5000, 10000].freeze
	V2_PACKET_SIZES = [250, 500, 750, 1000, 2500, 5000, 10000, 20000, 'Unlimited'].freeze

  V1_ASSET_PLANS = V1_PACKET_SIZES.each_with_object([]) { |elem, res| res << "#{elem} Packet" }.freeze
	V2_ASSET_PLANS = ((V2_PACKET_SIZES - ['Unlimited']).each_with_object([]) { |elem, res| res << "Upto #{elem} Packet" } << 'Unlimited Packet').freeze
  V3_ASSET_PLANS = ['500 Packet V3', 'Unlimited Packet V3'].freeze
  V3_PACKET_THRESHOLD = 500
  SUBSCRIPTION_ASSET_PLAN_MAPPING_COLUMNS = %w(asset_plan_id account_id subscription_id quantity)

	class << self
		# V1 and V2 renewal cycle combos
		def asset_packs
			unless const_defined? :ASSET_PACKS
				packs = select("id,name,size,amount,classic").where(name: V1_ASSET_PLANS + V2_ASSET_PLANS).to_a.each_with_object([]) do |asset_plan, arr|
					SubscriptionPlan::BILLING_CYCLE_KEYS_BY_TOKEN.keys.each do |plan_type|
						arr << [asset_plan.id, asset_plan.name.downcase.tr(" ", "_").concat("_#{plan_type}"),
								(asset_plan.size || "unlimited"), asset_plan.amount, "#{asset_plan.size}_#{plan_type}", asset_plan.name, asset_plan.classic]
					end
				end
				v3_packs = select("id,name,size,amount,classic").where(name: V3_ASSET_PLANS).to_a.each_with_object([]) do |asset_plan, arr|
					arr << [asset_plan.id, asset_plan.name.parameterize('_'),
									(asset_plan.size || "unlimited"), asset_plan.amount, "#{asset_plan.size}", asset_plan.name, asset_plan.classic]
				end
				const_set("ASSET_PACKS", packs + v3_packs)
			end
			ASSET_PACKS
		end

		[:v1, :v2, :v3].each do |version|
			define_method("#{version}_asset_packs") do
				unless const_defined? "#{version.upcase}_ASSET_PACKS".to_sym
					packs = asset_packs.select { |pack| const_get("#{version.upcase}_ASSET_PLANS").include?(pack[5]) }
					const_set("#{version.upcase}_ASSET_PACKS", packs)
				end
				const_get("#{version.upcase}_ASSET_PACKS")
			end
			# {"100_packet_annual"=>100, "100_packet_six_month"=>100,........., "10000_packet_monthly"=>10000}
			define_method("asset_sizes_by_#{version}_packets") do
				asset_packets = send("#{version}_asset_packs").map { |a| [a[2], a[1]] }
				asset_packets.each_with_object({}) { |item, h| h[item.last] = item.first }
			end
		end

		# {"100_packet_annual"=>1, "100_packet_six_month"=>1,..."unlimited_packet_annual"=>16, "unlimited_packet_six_month"=>16}
		def asset_pack_ids_by_key
			Hash[asset_packs.map { |a| [a[1], a[0]] }]
		end

		# addons_arr = [{:id => "2000_packet", :quantity => 2, :object => "addon"}, {},.........]
		# considering only from the applied packet excluding free asset. So set to nil if unlimited
		def total_asset_size(addons_arr = [], plan_version = 'V3')
			return 0 if addons_arr.blank?
			asset_sizes_by_packets = send("asset_sizes_by_#{plan_version.downcase}_packets")
			return nil if addons_arr.any? { |addon| asset_sizes_by_packets[addon[:id]] == "unlimited" } # unlimited asset packet
			addons_arr.inject(0) { |total_size, hash| (total_size + (asset_sizes_by_packets[hash[:id]] * hash[:quantity])) }
		end

		# To process subscription_asset_plan object and convert to required format of asset_addons
		# asset_addons_list - Array of Activerecord objects of subscription_asset_plan
		def subscription_asset_plans_arr(asset_addons_list, renewal_period, v3_plan = false)
			asset_plan_arr = []
			asset_packets_list = Itil::AssetPlan.asset_pack_ids_by_key
			asset_addons_list.each do |asset_addon|
				packet =
					if v3_plan
						asset_packets_list.key(asset_addon.asset_plan_id)
					else
						asset_packets_list.detect { |k, v| v == asset_addon.asset_plan_id && k.ends_with?("#{SubscriptionPlan::BILLING_CYCLE_TOKEN_BY_KEYS[renewal_period]}") }.first
					end
				asset_plan_arr.push({id: packet, quantity: asset_addon.quantity})
			end
			asset_plan_arr
		end

		# PRICING REVAMP GA - set the default V3 to true
		#  {"Upto 250 "=>250, "Upto 500 "=>500,... "Upto 10000 "=>10000, "Unlimited "=>"unlimited"}
		def asset_names(plan_version = 'V2') # used for display in the Pricing dropdown. Upto 250, Upto 500 etc
			case plan_version
				when 'V1'
					V1_PACKET_SIZES.each_with_object({}) { |size, res| res[size] = size }
				when 'V2'
					(V2_PACKET_SIZES - ['Unlimited']).each_with_object({}) { |size, res| res["Upto #{size}"] = size }.merge("Unlimited" => 'unlimited')
				when 'V3'
					Itil::AssetPlan::V3_ASSET_PLANS.each_with_object({}) do |elem, res|
						replaced_str = elem.gsub(' Packet V3', '')
						res[replaced_str] = replaced_str.downcase
						if replaced_str.casecmp?("unlimited")
							res.except!(replaced_str)
							res[I18n.t("itil_downgrade.unlimited")] = replaced_str.downcase;
						end
					end
			end
		end

		def plans_hash_arr(size, renewal_period, plan_version)
			if plan_version.eql?('V3')
				result = []
				return result if size == 0
				v3_packets = asset_sizes_by_v3_packets.invert
				packet, quantity = size.nil? ? [ v3_packets['unlimited'], 1 ] : [ v3_packets[V3_PACKET_THRESHOLD], (size.to_f / V3_PACKET_THRESHOLD).ceil ]
				result << {id: packet, quantity: quantity}
				result
			elsif plan_version.eql?('V1')
				classic_plans_hash_arr(size, renewal_period)
			else
				result = []
				return result if size == 0 # Free plan alone available
				max_threshold = size || "unlimited"
				packet = asset_sizes_by_v2_packets.keys.detect { |elem| elem.ends_with?("#{max_threshold}_packet_#{SubscriptionPlan::BILLING_CYCLE_TOKEN_BY_KEYS[renewal_period]}") }
				packet = choose_new_packet size, renewal_period if packet.nil?
				result << {id: packet, quantity: 1}
			end
		end

		# --------------------			V2 PACKETS PROCESSING STARTS

		def choose_new_packet(size, renewal_period)
			packet_sizes = V2_PACKET_SIZES - ['Unlimited']
			max_threshold = packet_sizes.detect { |elem| elem >= size }
			max_threshold = "unlimited" if max_threshold.nil?
			asset_sizes_by_v2_packets.keys.detect { |elem| elem.ends_with?("#{max_threshold}_packet_#{SubscriptionPlan::BILLING_CYCLE_TOKEN_BY_KEYS[renewal_period]}") }
		end

		def max_threshold(size, free_assets = nil, plan_version = 'V2') # Determine the packet the size will fall into
			return ['unlimited', 1] if size.nil?
			return [size, 1] if size.zero? # asset_size is 0 - implies chargeable assets is 0 / free asset cases
			if plan_version.eql?('V3') # Packets of 500
				return [ V3_PACKET_THRESHOLD, 1 ] if size <= V3_PACKET_THRESHOLD
				size = size - free_assets.to_i
				no_of_packs = size / V3_PACKET_THRESHOLD
				no_of_packs = no_of_packs + 1 unless (size % V3_PACKET_THRESHOLD).zero?
				[ V3_PACKET_THRESHOLD, no_of_packs ]
			else
				packet_sizes = V2_PACKET_SIZES - ['Unlimited']
				return "unlimited" if size > packet_sizes.max
				[packet_sizes.detect { |elem| (elem + free_assets.to_i) >= size } , 1]
			end
		end

		# --------------------			V2 PACKETS PROCESSING ENDS HERE

		# --------------------			V1 PACKETS PROCESSING STARTS
		def classic_plans_hash_arr(size, renewal_period)
			size_arr = plans_size_arr(size)
			# this logic is to find the best combination by comparing the total amount of the packs
			# amount = total_amount size_arr
			# size_arr_with_flag = plans_size_arr(size,true)
			# amount_with_flag = total_amount size_arr_with_flag
			# size_arr = ((amount_with_flag <=> amount) <= 0) ? size_arr_with_flag : size_arr
			# size_arr = ((amount <=> amount_with_flag) <= 0) ? size_arr : size_arr_with_flag
			uniq_size_arr = size_arr.uniq
			uniq_size_arr.inject([]) do |result, size|
				result << {id: asset_sizes_by_v1_packets.keys.detect { |elem| elem.ends_with?("#{size}_packet_#{SubscriptionPlan::BILLING_CYCLE_TOKEN_BY_KEYS[renewal_period]}") },
									 quantity: size_arr.count(size)}
			end
		end

		# flag is to find another combination for given size value
		# suppose, given size is 1700, then without flag the array will be [1000, 500, 100, 100]
		# with flag the array will be [2000]
		def plans_size_arr(size, flag = false, arr = [])
			size = size.to_i
			return (arr << size) if V1_PACKET_SIZES.include? size
			min, max = V1_PACKET_SIZES.min, V1_PACKET_SIZES.max
			return (arr << min) if size > 0 && size <= min
			if size >= max
				arr << max
				size = size - max
				return arr if size == 0
				return plans_size_arr(size, flag, arr)
			end
			V1_PACKET_SIZES.each_cons(2) do |p|
				first, second = p[0], p[1] - 1
				first, second = p[0] + 1, p[1] if flag
				if size.between?(first, second)
					arr << (flag ? second : first)
					size = size - (flag ? second : first)
					return arr if size <= 0
					return plans_size_arr(size, flag, arr)
				end
			end
			arr
		end

		# --------------------			V1 PACKETS PROCESSING ENDS HERE
		# --------------------

		def plan_code
			name.downcase.tr(" ", "_")
		end
	end
end
