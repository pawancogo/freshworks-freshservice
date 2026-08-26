module Enrichment::SelfServiceCentralEnricher
	extend ActiveSupport::Concern

	include Enrichment::Constant

	attr_reader :parent

	[:create,:update,:delete].each do |event|
		define_method(event) do |arguments|
			event = :destroy if event == :delete
			payload = get_base_payload(arguments[:properties],arguments[:actor],arguments[:action_epoch])
			payload[:payload_type] = "#{parent.name}_#{event}"
			payload[:payload][:action] = event
			payload[:payload][:object].update({changes: arguments[:changes]}) if !arguments[:changes].blank?
			payload
		end
	end

	def initialize(parent)
		@parent = parent
	end

	private

	def get_base_payload(properties,actor,action_epoch)
		properties.symbolize_keys!
		actor.symbolize_keys!
		{
			service: AppConfig[:app_name],
			account_id: Account.current.id.to_s,
			payload: {
				type: parent.name,
				object: {
					properties: properties
				},
				action_epoch: action_epoch,
				actor: { id: actor[:id], type: actor[:type]}
			}
		}	
	end
end