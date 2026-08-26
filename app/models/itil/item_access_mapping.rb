class Itil::ItemAccessMapping < ApplicationRecord
	self.table_name = "item_access_mappings"

    ACCESSIBLE_TYPES = [
      [ :requester_group,  1 ], # Itil::RequesterGroup
      [ :itil_department, 2 ], # Itil::Department
      [ :agent_group, 3], # Group
      [ :workspace, 4] # Client
    ]

    # ACCESSIBLE_TYPES_BY_KEY = Hash[ACCESSIBLE_TYPES.map { |i| [i[2], i[1]] }]
    ACCESSIBLE_VALUE_BY_SYMBOL = Hash[ACCESSIBLE_TYPES.map { |i| [i[0], i[1]] }]
    ACCESSIBLE_SYMBOL_BY_VALUE = Hash[ACCESSIBLE_TYPES.map { |i| [i[1], i[0]] }]

    belongs_to_account

    belongs_to :announcement, class_name: "Itil::Announcement"
    
    belongs_to :requester_group, -> { 
      where(item_access_mappings: { accessible_type: ACCESSIBLE_VALUE_BY_SYMBOL[:requester_group]})
    }, class_name: 'Itil::RequesterGroup', foreign_key: :accessible_id
    belongs_to :department, -> { 
      where(item_access_mappings: { accessible_type: ACCESSIBLE_VALUE_BY_SYMBOL[:itil_department] })
    }, class_name: 'Itil::Department', foreign_key: :accessible_id
    belongs_to :group, -> {
      where(item_access_mappings: { accessible_type: ACCESSIBLE_VALUE_BY_SYMBOL[:agent_group] })
    }, class_name: 'Group', foreign_key: :accessible_id, inverse_of: 'itil_item_access_mapping'
    belongs_to :visible_workspace, -> {
      where(item_access_mappings: { accessible_type: ACCESSIBLE_VALUE_BY_SYMBOL[:workspace] })
    }, class_name: 'Workspace', primary_key: :display_id, foreign_key: :accessible_id, inverse_of: 'itil_item_access_mappings'

    def self.accessibles_by_type(mod)
      mod.accessibles.select("id, accessible_id, accessible_type, account_id").inject({requester_group: [],
        itil_department: []}) do |hash, ele|
          key = ACCESSIBLE_SYMBOL_BY_VALUE[ele.accessible_type]
          hash[key] << ele
          hash
      end
    end

    def requester_group?
      accessible_type == ACCESSIBLE_VALUE_BY_SYMBOL[:requester_group]
    end

    def department?
      accessible_type == ACCESSIBLE_VALUE_BY_SYMBOL[:itil_department]
    end

    def agent_group?
      accessible_type == ACCESSIBLE_VALUE_BY_SYMBOL[:agent_group]
    end

    def visible_workspace?
      accessible_type == ACCESSIBLE_VALUE_BY_SYMBOL[:workspace]
    end
end
