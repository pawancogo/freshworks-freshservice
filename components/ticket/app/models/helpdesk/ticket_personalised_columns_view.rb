class Helpdesk::TicketPersonalisedColumnsView < Wf::PersonalisedColumnsView

   FILTER_TYPE = {:default_ticket_filter => 3}

   
   belongs_to_account

   belongs_to :user, class_name: 'User'
end