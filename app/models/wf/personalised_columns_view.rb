class Wf::PersonalisedColumnsView < ApplicationRecord
	
	serialize :data_set
	belongs_to_account
	belongs_to :user, class_name: "User"

	# handle_record_not_unique(index: "index_per_col_views_account_id_user_id_filter_type_id_filter_id", message: { filter_id: :taken })
	validates :filter_id, uniqueness: { scope: [:account_id, :user_id, :filter_type_id, :workspace_id] }
	validates_presence_of :data_set

	before_create :set_user_id

  scope :in_workspace, lambda { |workspace|
    if workspace.is_a?(Workspace)
      where(workspace_id: workspace.display_id, user_id: User.current.id)
    else
      where(user_id: User.current.id)
    end
  }

	def data_set=(value)
		# sample value - {:columns=>{"name"=>"1", "impact"=>"2"}, :sort=>{"column_name"=>"impact", "order"=>"asc"}}
		modified_data = value.each_with_object({}) do |(k,v),res|
			res[k] = v.each_with_object({}) {|(k1,v1),res1| res1[RailsFullSanitizer.sanitize(k1.to_s.dup)] = RailsFullSanitizer.sanitize(v1) }
		end
		write_attribute(:data_set,modified_data.to_json)
	end

	 def data_set
        data = read_attribute(:data_set)
        data.is_a?(String) ? JSON.parse(data) : data
     end
     
    def data_set= value
      write_attribute(:data_set, value.blank? ? nil : value.to_json)
    end
	private
		
		def set_user_id
			self.user_id = User.current.id if self.user_id.blank? && User.current
		end
end