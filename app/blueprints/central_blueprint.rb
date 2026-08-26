# frozen_string_literal: true

class CentralBlueprint < Blueprinter::Base

	view :v2 do

    include_view :common_view

		field :payload_type do |obj, options|
			options[:payload_type]
		end

		field :payload do |obj, options|
			{
        account_type: Account.current.present? ? Account.current.mode : options[:account_type],
        cloud_type: ::Account.current.present? ? ::Account.current.cloud_type : options[:cloud_type],
				accept: options[:accept],
				mkp_accept: options[:mkp_accept],
				model: options[:class_name],
				actor: options[:actor_payload],
				action: options[:central_operation],
				action_epoch: options[:action_epoch],
				event_timestamp: options[:event_timestamp],
				changes: options[:central_changes],
				uuid: "#{options[:event_uuid]}-#{options[:payload_type]}",
				account_full_domain: (Account.current ? Account.current.full_domain : options[:full_domain]),
				product_push_timestamp: Time.zone.now,
				event_info: options[:event_info],
				model_properties: options[:central_properties],
				associations: options[:associations] || {}
			}
		end

		field :routing_key, if: ->(_obj, options) { options[:routing_key].present? } do |_obj, options|
			options[:routing_key]
		end
	end

  view :whaas do
    include_view :common_view
    field :payload do |obj|
      obj[:payload]
    end

    field :payload_type do |obj|
      obj[:payload_type]
    end
  end

  view :common_view do
    field :service do |_obj, _options|
      'freshservice'
    end

    field :account_id do |_obj, options|
      Account.current.present? ? Account.current.id.to_s : options[:account_id]
    end

    field :freshid_account_id do |_obj, options|
      Account.current.present? ? Account.current.freshid_account_id.to_s : options[:freshid_account_id]
    end

    field :pod do |_obj, _options|
      PodConfig['CURRENT_POD']
    end

    field :region do |_obj, _options|
      PodConfig['CURRENT_REGION']
    end

    field :payload_version do |_obj, options|
      options[:payload_version] || '1.0.0'
    end
  end
end
