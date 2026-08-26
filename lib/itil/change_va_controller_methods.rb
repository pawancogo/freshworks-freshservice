# common methods between change va and observer controllers. will be removed after refactoring.
module Itil::ChangeVaControllerMethods
  include Itil::ApprovalHelperMethods

  private 

    def cab_approval_choices
      @cab_choices = current_account.cabs.select("id, name")
      cab_choices = @cab_choices.map{|c| [c.id, c.name]}
      cab_choices.insert(0,[-1, "Select Cab"])
    end

    def nested_cab_choices
      nested_choices = []
      @cab_choices.each do |cab|
        nested_choices << [cab.id, cab.agents.select("users.id,users.name,users.#{User.last_name}")
          .map{|a| [a.id, a.name]}]
      end
      nested_choices.insert(0,[-1, []])
    end    
end