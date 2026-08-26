class Enrichment::Actor

	include Enrichment::Constant
	
	attr_accessor :type, :id, :name, :original_user_id, :original_user_name

	def initialize args={}
		@type = args[:type].blank? ? USER_TYPE : args[:type]
		@id = args[:id].blank? ? (User.current ? User.current.id : (Account.current ? Account.current.system_user_from_cache&.id.to_i : 0)) : args[:id]
		@name = args[:name].blank? ? (User.current ? User.current.name : 'System') : args[:name]
		@original_user_id = args[:original_user_id] || Current.original_user
		@original_user_name = args[:original_user_name] || Account.current.technicians.select(:name, :string_uc02).find_by(id: @original_user_id)&.name if @original_user_id
	end

end