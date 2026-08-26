 #vel - make this file as common to both client and server -Done
module Itil::CustomReports::Common::CmdbCustomReports
    extend ActiveSupport::Concern
    included do
        attr_accessor :rmq_cmdb_details
    end
     
    def to_rmq_json(action=nil)
        rmq_cmdb_details ||= store_asset_dataset action
    end

    def store_asset_dataset action
        asset_defaults = {
        :account_id => account_id,
        :asset_id => id,
        :created_at => created_at
        }
        # asset_defaults[:actor_id] = User.current.id unless ["destroy", nil].include? action
        asset_defaults[:actor_id] = User.current.id unless User.current.nil?
        asset_defaults
      
    end
end
